# 第三方组件与合规基线

VioletDesk 的源码基于 **RustDesk 1.5.5** 公开仓库修改而来，完整保留上游版权、贡献者历史与根目录 `LICENCE`（GNU AGPL v3）。派生版本继续按 AGPL-3.0 提供，与 RustDesk 官方无隶属或背书关系；公开源码仓库地址为 <https://github.com/jianling17/VioletDesk>。分发修改后的二进制时，须同步提供对应的完整源码与构建说明。

## 修改记录声明（AGPL-3.0 第 5(a) 条）

- **2026-12-25**：独立 Android 包名 `top.v1olet.violetdesk`，移除移动端被控/聊天/语音通话/账号登录外壳及 `RECORD_AUDIO`/无障碍/被控前台服务冗余权限与配置，替换为原创 VioletDesk 图标；新增 VioletDesk 紫罗兰 UI 层（主页、设备页、私有中继配置与端口体检/部署模板、精简设置页）、单设备局域网优先与远程中继自动回退智能路由、连接质量浮标、可自定义左右胶囊侧边栏（支持右侧直达贴边控制抽屉与 Violet 风格更多动作）、触屏/触摸板双模手势、物理方向悬浮鼠键板及自定义悬浮快捷键映射 MVP。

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
