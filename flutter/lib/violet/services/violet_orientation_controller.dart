import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';

/// Android / Material 标准平板最短边逻辑像素阈值（600dp）。
const double kVioletTabletShortestSideThreshold = 600.0;

/// 远控会话内的屏幕方向模式：
/// - [landscape]：锁定横屏（正反横握自适应，手机端默认）
/// - [portrait]：锁定竖屏
/// - [auto]：根据手机/平板陀螺仪与重力传感器自动横竖屏切换（平板端默认）
enum VioletRemoteOrientationMode {
  landscape,
  portrait,
  auto,
}

extension VioletRemoteOrientationModeX on VioletRemoteOrientationMode {
  String get nativeValue {
    switch (this) {
      case VioletRemoteOrientationMode.landscape:
        return 'landscape';
      case VioletRemoteOrientationMode.portrait:
        return 'portrait';
      case VioletRemoteOrientationMode.auto:
        return 'auto';
    }
  }

  String get label {
    switch (this) {
      case VioletRemoteOrientationMode.landscape:
        return '横屏';
      case VioletRemoteOrientationMode.portrait:
        return '竖屏';
      case VioletRemoteOrientationMode.auto:
        return '自动旋转';
    }
  }

  String get shortLabel {
    switch (this) {
      case VioletRemoteOrientationMode.landscape:
        return '横屏';
      case VioletRemoteOrientationMode.portrait:
        return '竖屏';
      case VioletRemoteOrientationMode.auto:
        return '自动';
    }
  }

  String get toastMessage {
    switch (this) {
      case VioletRemoteOrientationMode.landscape:
        return '已切换为横屏模式';
      case VioletRemoteOrientationMode.portrait:
        return '已切换为竖屏模式';
      case VioletRemoteOrientationMode.auto:
        return '已开启陀螺仪自动横竖屏';
    }
  }

  IconData get icon {
    switch (this) {
      case VioletRemoteOrientationMode.landscape:
        return Icons.screen_lock_landscape_rounded;
      case VioletRemoteOrientationMode.portrait:
        return Icons.screen_lock_portrait_rounded;
      case VioletRemoteOrientationMode.auto:
        return Icons.screen_rotation_rounded;
    }
  }

  VioletRemoteOrientationMode get next {
    switch (this) {
      case VioletRemoteOrientationMode.landscape:
        return VioletRemoteOrientationMode.portrait;
      case VioletRemoteOrientationMode.portrait:
        return VioletRemoteOrientationMode.auto;
      case VioletRemoteOrientationMode.auto:
        return VioletRemoteOrientationMode.landscape;
    }
  }

  List<DeviceOrientation> get preferredOrientations {
    switch (this) {
      case VioletRemoteOrientationMode.landscape:
        return const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ];
      case VioletRemoteOrientationMode.portrait:
        return const [
          DeviceOrientation.portraitUp,
        ];
      case VioletRemoteOrientationMode.auto:
        return const [
          DeviceOrientation.portraitUp,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ];
    }
  }
}

typedef VioletSetPreferredOrientationsFn = Future<void> Function(
  List<DeviceOrientation> orientations,
);
typedef VioletInvokeNativeOrientationFn = Future<void> Function(String mode);
typedef VioletShortestSideFn = double Function();

class VioletOrientationController {
  VioletOrientationController({
    VioletSetPreferredOrientationsFn? setPreferredOrientations,
    VioletInvokeNativeOrientationFn? invokeNativeOrientation,
    VioletShortestSideFn? shortestSideProvider,
    bool? useAndroidNative,
  })  : _setPreferredOrientations =
            setPreferredOrientations ?? SystemChrome.setPreferredOrientations,
        _invokeNativeOrientation =
            invokeNativeOrientation ?? _defaultInvokeNativeOrientation,
        _shortestSideProvider =
            shortestSideProvider ?? _defaultShortestSideProvider,
        _useAndroidNative = useAndroidNative ?? isAndroid;

  static final VioletOrientationController instance =
      VioletOrientationController();

  final VioletSetPreferredOrientationsFn _setPreferredOrientations;
  final VioletInvokeNativeOrientationFn _invokeNativeOrientation;
  final VioletShortestSideFn _shortestSideProvider;
  final bool _useAndroidNative;

  static Future<void> _defaultInvokeNativeOrientation(String mode) async {
    try {
      await gFFI.invokeMethod('set_screen_orientation', mode);
    } catch (error) {
      debugPrint('set_screen_orientation($mode) failed: $error');
    }
  }

  static double _defaultShortestSideProvider() {
    try {
      final views = WidgetsBinding.instance.platformDispatcher.views;
      if (views.isEmpty) return 0;
      final view = views.first;
      final dpr = view.devicePixelRatio;
      if (dpr <= 0) return 0;
      return view.physicalSize.shortestSide / dpr;
    } catch (_) {
      return 0;
    }
  }

  /// 是否为平板或大屏折叠屏展开态（逻辑最短边 >= 600dp）。
  bool get isTabletFormFactor =>
      _shortestSideProvider() >= kVioletTabletShortestSideThreshold;

  /// 进入远控会话时的默认方向：
  /// - 手机默认强制横屏；
  /// - 平板默认跟随设备当前横/竖姿态（陀螺仪自动）。
  VioletRemoteOrientationMode get defaultRemoteMode => isTabletFormFactor
      ? VioletRemoteOrientationMode.auto
      : VioletRemoteOrientationMode.landscape;

  /// 应用非远控界面的默认方向：
  /// - 手机强制竖屏；
  /// - 平板解除竖屏锁定，自由横竖屏以适配支架/键盘。
  Future<void> applyAppDefaultOrientation() async {
    if (_useAndroidNative) {
      await _invokeNativeOrientation('default');
      return;
    }
    final mode = isTabletFormFactor
        ? VioletRemoteOrientationMode.auto
        : VioletRemoteOrientationMode.portrait;
    await applyRemoteMode(mode);
  }

  Future<void> applyRemoteMode(VioletRemoteOrientationMode mode) async {
    if (_useAndroidNative) {
      // Android 走原生 ActivityInfo 方向控制，确保 auto 模式可直接响应陀螺仪/重力传感器
      await _invokeNativeOrientation(mode.nativeValue);
      return;
    }
    try {
      await _setPreferredOrientations(mode.preferredOrientations);
    } catch (error) {
      debugPrint('setPreferredOrientations(${mode.nativeValue}) failed: $error');
    }
  }
}
