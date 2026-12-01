#!/usr/bin/env bash
# shellcheck disable=SC2034
# motty-bin upstream hook for aur-auto.
#
# Contract (see scripts/update-package.sh):
#   pkg_detect_latest                 -> echo latest version (no leading v)
#   pkg_get_update_params <version>   -> echo "<url> <filename> <pkgver> <hash_algo> <checksum>"
#   pkg_update_files <url> <fn> <ver> <algo> <checksum>
#
# Source/URL lines in the PKGBUILD reference ${pkgver} and ${_release}, so only
# pkgver/pkgrel and the three sha256 arrays have to be rewritten on each bump.

_UPSTREAM_REPO="t8y2/motty"
_RELEASE_BASE="https://github.com/${_UPSTREAM_REPO}/releases/download"
_RAW_BASE="https://raw.githubusercontent.com/${_UPSTREAM_REPO}"

_motty_sha_x86=""
_motty_sha_aarch64=""

_dl() {
	curl -fsSL --retry 4 --retry-delay 3 --retry-all-errors --connect-timeout 20 "$@"
}

pkg_detect_latest() {
	local api="https://api.github.com/repos/${_UPSTREAM_REPO}/releases/latest"
	local tag_url ver json

	# 先读 releases/latest 的跳转地址，不消耗 API 配额
	if tag_url="$(_dl -o /dev/null -w '%{url_effective}' "https://github.com/${_UPSTREAM_REPO}/releases/latest" 2>/dev/null)"; then
		ver="${tag_url##*/}"
		ver="${ver#v}"
		if [[ $ver =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
			printf '%s\n' "$ver"
			return 0
		fi
	fi

	json="$(_dl "$api")" || return 1
	ver="$(printf '%s\n' "$json" | grep -Po '"tag_name":\s*"v?\K[0-9]+\.[0-9]+\.[0-9]+')"
	if [[ -z $ver ]]; then
		echo "无法从 ${api} 解析版本号" >&2
		return 1
	fi
	printf '%s\n' "$ver"
}

_pkg_hash_of() {
	sha256sum "$1" | awk '{print $1}'
}

# Sets _motty_sha_x86 / _motty_sha_aarch64 for the given version.
# Prefers upstream SHA256SUMS; falls back to downloading the artifacts.
_motty_resolve_hashes() {
	local version="$1"
	local base="${_RELEASE_BASE}/v${version}"
	local x86_fn="motty-${version}-linux-amd64.tar.gz"
	local arm_fn="motty-${version}-linux-arm64.tar.gz"
	local sums="" tmp

	_motty_sha_x86=""
	_motty_sha_aarch64=""

	if sums="$(_dl "${base}/SHA256SUMS" 2>/dev/null)"; then
		_motty_sha_x86="$(printf '%s\n' "$sums" | awk -v f="$x86_fn" '$2==f{print $1}')"
		_motty_sha_aarch64="$(printf '%s\n' "$sums" | awk -v f="$arm_fn" '$2==f{print $1}')"
	fi

	tmp="$(mktemp -d)"
	if [[ ! ${_motty_sha_x86} =~ ^[0-9a-f]{64}$ ]]; then
		_dl -o "${tmp}/${x86_fn}" "${base}/${x86_fn}" || {
			rm -rf "$tmp"
			return 1
		}
		_motty_sha_x86="$(_pkg_hash_of "${tmp}/${x86_fn}")"
	fi
	if [[ ! ${_motty_sha_aarch64} =~ ^[0-9a-f]{64}$ ]]; then
		_dl -o "${tmp}/${arm_fn}" "${base}/${arm_fn}" || {
			rm -rf "$tmp"
			return 1
		}
		_motty_sha_aarch64="$(_pkg_hash_of "${tmp}/${arm_fn}")"
	fi
	rm -rf "$tmp"

	[[ ${_motty_sha_x86} =~ ^[0-9a-f]{64}$ && ${_motty_sha_aarch64} =~ ^[0-9a-f]{64}$ ]]
}

pkg_get_update_params() {
	local version="$1"
	local base="${_RELEASE_BASE}/v${version}"
	local x86_fn="motty-${version}-linux-amd64.tar.gz"

	_motty_resolve_hashes "$version" || {
		echo "无法获得 motty ${version} 的安装包校验值" >&2
		return 1
	}

	printf '%s %s %s %s %s\n' "${base}/${x86_fn}" "${x86_fn}" "${version}" "sha256" "${_motty_sha_x86}"
}

pkg_update_files() {
	local url="$1" filename="$2" pkgver="$3" hash_algo="$4" checksum="$5"
	local pkgbuild="${PKG_DIR}/PKGBUILD"
	local lic_hash="" tmp_lic

	_motty_resolve_hashes "$pkgver" || {
		echo "无法获得 motty ${pkgver} 的安装包校验值" >&2
		return 1
	}

	# LICENSE 走远程 source，重新计算其 sha256；失败则沿用 PKGBUILD 现值
	tmp_lic="$(mktemp)"
	if _dl -o "$tmp_lic" "${_RAW_BASE}/v${pkgver}/LICENSE"; then
		lic_hash="$(_pkg_hash_of "$tmp_lic")"
	else
		lic_hash="$(sed -n "s/^sha256sums=('\([0-9a-f]\{64\}\)')/\1/p" "$pkgbuild" | head -n1)"
	fi
	rm -f "$tmp_lic"

	if [[ ! ${lic_hash} =~ ^[0-9a-f]{64}$ ]]; then
		echo "无法确定 LICENSE 校验值" >&2
		return 1
	fi

	sed -i "s/^pkgver=.*/pkgver=${pkgver}/" "$pkgbuild"
	sed -i "s/^pkgrel=.*/pkgrel=1/" "$pkgbuild"
	sed -i "s|^sha256sums=.*|sha256sums=('${lic_hash}')|" "$pkgbuild"
	sed -i "s/^sha256sums_x86_64=.*/sha256sums_x86_64=('${_motty_sha_x86}')/" "$pkgbuild"
	sed -i "s/^sha256sums_aarch64=.*/sha256sums_aarch64=('${_motty_sha_aarch64}')/" "$pkgbuild"
}
