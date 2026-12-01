<!-- 该文件由 scripts/build-readme.sh 自动生成，请勿手动编辑。 -->

# aur-auto

[![AUR 维护者](https://img.shields.io/badge/AUR-hup2c-1793D1?logo=arch-linux&logoColor=white)](https://aur.archlinux.org/packages?SeB=m&K=hup2c)

使用 GitHub Actions 自动维护 Arch User Repository 软件包的工具集。

## 项目概览
- 每个包通过 `pkgs/<pkgname>/upstream.sh` 钩子检测上游新版本。
- 自动更新 PKGBUILD 元数据，在 clean chroot 中构建并推送至 AUR。

## 维护者
- hup2c `<huping@cmict.chinamobile.com>`

## 软件包
| Package | Description | Upstream | Version | Build Status |
| --- | --- | --- | --- | --- |
| `motty-bin` | SSH, SFTP, port forwarding, VNC/RDP and AI assistant in one native window | `motty-bin` | 0.4.47 | [![Build Status](https://img.shields.io/github/actions/workflow/status/hup2c/aur-auto/build-and-publish.yml?branch=main&logo=github&label=build)](https://github.com/hup2c/aur-auto/actions/workflows/build-and-publish.yml) |

文档或元数据更新后，请运行 `scripts/build-readme.sh` 重新生成 README。
