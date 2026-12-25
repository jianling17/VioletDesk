# 第三方组件与合规基线

VioletDesk 的源码来自 RustDesk 公开仓库，保留上游版权、贡献者历史和 `LICENSE`。派生版本继续按 AGPL-3.0 提供；公开仓库地址为 <https://github.com/jianling17/VioletDesk>。分发修改后的二进制时，需要同时提供对应的完整源码和构建说明。

## 上游运行时依赖清单的来源

本文件不手工抄写数百个间接依赖，仓库中的锁定文件是版本依据：

| 层面 | 锁文件或清单 | 主要组件 |
| --- | --- | --- |
| Rust 核心 | `Cargo.lock`，包含根包和工作区 crate | `hbb_common`、`base`、`scrap`、`enigo`、`clipboard` 及 RustDesk 核心 |
| Flutter 界面 | `flutter/pubspec.lock` | `flutter_rust_bridge 1.80.1` 与 Flutter 包 |
| Windows/macOS/Linux 原生媒体库 | `vcpkg.json` 和 vcpkg baseline | `aom`、`libjpeg-turbo`、`opus`、`libvpx`、`libyuv`、`mfx-dispatch`、`ffmpeg`；Windows x64 启用 AMF、NVENC、QSV 静态特性 |
| Android 原生媒体库 | `vcpkg.json` | `cpu-features`、`aom`、`libjpeg-turbo`、`opus`、`libvpx`、`libyuv`、`ffmpeg` |
| 共享子模块 | `libs/hbb_common` gitlink | 上游提交 `4aa4ed26519b15ede45ca3fa5b955c687b4cd3ae` |

工具链固定版本见 [ENVIRONMENT.md](ENVIRONMENT.md)。软件的许可原文以其各自仓库和包元数据为准；正式发布前从锁定依赖生成 SBOM，并复核新增依赖的许可证兼容性。

## 密钥与私有信息

- 仓库不保存真实服务器 IP、域名、公钥、私钥、账号密码、Android keystore 或 Windows 签名证书。
- 测试中继信息只放在本地被 `.gitignore` 排除的环境文件或 CI secret 中；示例模板使用 `.invalid` 域名和显式占位符。
- 生成的桥接文件、构建目录、虚拟环境和本地日志不属于功能源码提交。
