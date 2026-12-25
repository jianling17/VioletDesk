# VioletDesk 1.5.5 基线构建记录

记录日期：2026-12-25。构建源码为 `upstream-sync` 指向的 RustDesk 1.5.5 提交 `c8fcee54fa301850cbe22190e0c2dc38ba4f67bf`；工具化提交 `59f8c62ec` 只新增文档、检查/补齐脚本和忽略规则，不修改 RustDesk 行为。

## 环境门槛

`scripts/violetdesk/check-environment.ps1 -SkipDependencies` 的工具链检查为 20/20 通过；补齐脚本在本机再次运行后全部保留现有组件并正常退出。完整检查为 21/22：Android 原生依赖存在，Windows `x64-windows-static` 安装树在该产物构建完成后又被共用 `--x-install-root` 的 Android vcpkg 安装替换，因此当前只缺该目录。两个已构建产物不受影响；重编 Windows 前需用相同 triplet 重新安装其 vcpkg 依赖，Android 依赖可复用。

## Windows x64

状态：**构建成功**。

- 工作目录：仓库根目录。
- 命令：

```powershell
.\.venv\Scripts\python.exe .\build.py --portable --flutter --skip-portable-pack --hwcodec --vram
```

- 上游输出目录：`flutter\build\windows\x64\runner\Release`，共 91 个文件，约 79.1 MiB。
- `rustdesk.exe`：421,888 字节，文件/产品版本 `1.5.5+73`，SHA-256 `B8FC2CDA0BA9DAB81A930FA22867CD145F66F29E91BEB01D8358241B050051C8`。
- 主逻辑位于同目录 `librustdesk.dll`，因此发布校验以完整目录压缩包为准。
- 可移植压缩包：[VioletDesk-baseline-1.5.5-windows-x64-portable.zip](../../../VioletDesk-artifacts/VioletDesk-baseline-1.5.5-windows-x64-portable.zip)，33.8 MiB，SHA-256 `546ED2CA35692DED1A90FC1C5D6313E6C2FAAB91F5DE07E56A9FE28EC80A436D`。
- Rust release 构建只有上游已有警告，没有编译错误。Flutter Windows 打包耗时约 125.7 秒并成功生成可执行文件。

本机首次 Flutter 打包曾因 Flutter 3.24.5 未映射 Visual Studio 18 而失败；在 Flutter SDK 外部工具层加入生成器映射并清理旧的失败 CMake 缓存后构建成功。该兼容处理记录在 [ENVIRONMENT.md](ENVIRONMENT.md)，未修改被构建的 RustDesk 源码。

## Android arm64-v8a

状态：**构建、签名与 APK 校验均成功**。

- 原生媒体依赖通过上游 `flutter/build_android_deps.sh arm64-v8a` 安装，使用仓库的 `res/vcpkg-triplets/arm64-android.cmake`。Windows 主机把 NDK LLVM `bin` 放入 `PATH`，并提供 AOM 期望的 `as.exe` 别名。
- Rust 目标为 `aarch64-linux-android`，API 21，release 特性 `flutter,hwcodec`。Windows 主机绕过了 cargo-ndk 3.1.2 的包装器路径问题，直接设置 NDK Clang、LLVM ar/ranlib、API 21 标志和 linker；同时使用从 libsodium 1.0.22 源码为 Android API 21 构建的静态库。最终 Cargo 退出码 0，日志为 `Finished release [optimized] target(s) in 10m 23s`，只有上游警告。
- Cargo 实际上游输出文件名为 `target\aarch64-linux-android\release\liblibrustdesk.so`，38,106,432 字节（36.34 MiB），SHA-256 `84878862B0DB8C584376EB8EE57EE98EC4F5310E5C182D2E9A011A72C42072FF`。
- 按上游脚本约定，将它复制为 `flutter/android/app/src/main/jniLibs/arm64-v8a/librustdesk.so`；同目录还从 NDK r28c 复制了 `libc++_shared.so`，9,236,352 字节（8.81 MiB），SHA-256 `AB4E6C71B96B851DE45A8A9BD86369E7DBC2130A44B3B4520564BE94847910F2`。
- 调试 APK 命令：

```powershell
flutter build apk --debug --target-platform android-arm64 --split-per-abi
```

- 构建成功输出：`flutter\build\app\outputs\flutter-apk\app-arm64-v8a-debug.apk`，耗时 758.5 秒。首次 Gradle 运行补齐了缓存，并由 Gradle 自动安装插件所需的 Android SDK Platform 31、32、33、34；构建阶段只需 Java 8 过时警告，没有失败。
- 可安装调试包：[VioletDesk-baseline-1.5.5-android-arm64-debug.apk](../../../VioletDesk-artifacts/VioletDesk-baseline-1.5.5-android-arm64-debug.apk)，84,260,843 字节（80.36 MiB），SHA-256 `1BC67E0E13F0BDD0E665D4247D22EFA6016008468962D8D8373222CCFB955DD3`。
- `aapt dump badging`：包名 `com.carriez.flutter_hbb`，`versionName=1.5.5`，`versionCode=2073`，`minSdk=22`，`targetSdk=36`，唯一原生 ABI 为 `arm64-v8a`。
- APK 内核对到 `lib/arm64-v8a/librustdesk.so` 与 `lib/arm64-v8a/libc++_shared.so`。`apksigner verify` 退出码 0，签名为 Android Debug RSA 2048，v1 与 v2 校验均为 true。

Windows 主机交叉构建时为外部构建脚本临时应用了主机/目标系统判断兼容处理；`build.rs` 和 `flutter/pubspec.lock` 已恢复到基线内容，最终 APK 使用的是与上游 Android 目标一致的 Rust 源码。详细的 Windows 主机差异记录在 [ENVIRONMENT.md](ENVIRONMENT.md)。

## 真机与中继验收

B4 至 B7 尚未执行：当前环境没有已连接的 Android 物理真机，也没有可用的独立测试 VPS 与凭据。它们必须在真实设备上按 [TEST-PLAN.md](TEST-PLAN.md) 记录；本地构建成功不替代这些验收。

三个可行性实验（输入共存、虚拟屏/DPI 恢复、受限中继测量）尚未开始，本轮没有实现任何 VioletDesk 产品功能。
