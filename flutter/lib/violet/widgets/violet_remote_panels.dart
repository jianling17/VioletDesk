import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/toolbar.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/mobile/widgets/android_trackpad_region.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/services/violet_orientation_controller.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';

/// 供单元测试与真实 FFI 共用的远控组合键发送回调
typedef VioletSendKeyCallback = Future<void> Function({
  required String name,
  bool down,
  bool press,
  bool alt,
  bool ctrl,
  bool shift,
  bool command,
});

Future<void> sendVioletKeyToFfi(
  FFI ffi, {
  required String name,
  bool down = false,
  bool press = true,
  bool alt = false,
  bool ctrl = false,
  bool shift = false,
  bool command = false,
}) async {
  if (ffi.ffiModel.viewOnly || !ffi.inputModel.keyboardPerm) return;
  await bind.sessionInputKey(
    sessionId: ffi.sessionId,
    name: name,
    down: down,
    press: press,
    alt: alt,
    ctrl: ctrl,
    shift: shift,
    command: command,
  );
}

/// 统一管理移动端远控快捷组合键条的修饰键锁定与异常释放状态机
class VioletShortcutController extends ChangeNotifier {
  bool _ctrl = false;
  bool _alt = false;
  bool _shift = false;
  bool _win = false;

  bool get ctrl => _ctrl;
  bool get alt => _alt;
  bool get shift => _shift;
  bool get win => _win;

  bool get hasLockedModifiers => _ctrl || _alt || _shift || _win;

  List<String> get lockedLabels => [
        if (_ctrl) 'Ctrl',
        if (_alt) 'Alt',
        if (_shift) 'Shift',
        if (_win) 'Win',
      ];

  Future<void> toggleModifier(
    String mod,
    VioletSendKeyCallback onSendKey,
  ) async {
    bool next;
    String keyName;
    switch (mod) {
      case 'ctrl':
        _ctrl = !_ctrl;
        next = _ctrl;
        keyName = 'VK_CONTROL';
        break;
      case 'alt':
        _alt = !_alt;
        next = _alt;
        keyName = 'VK_MENU';
        break;
      case 'shift':
        _shift = !_shift;
        next = _shift;
        keyName = 'VK_SHIFT';
        break;
      default:
        _win = !_win;
        next = _win;
        keyName = 'Meta';
        break;
    }
    notifyListeners();
    try {
      await onSendKey(
        name: keyName,
        down: next,
        press: false,
        alt: _alt,
        ctrl: _ctrl,
        shift: _shift,
        command: _win,
      );
    } catch (error) {
      debugPrint('Violet modifier toggle failed ($keyName): $error');
    }
  }

  Future<void> pressKey(
    String name,
    VioletSendKeyCallback onSendKey, {
    bool alt = false,
    bool ctrl = false,
    bool shift = false,
    bool command = false,
  }) async {
    try {
      await onSendKey(
        name: name,
        down: false,
        press: true,
        alt: alt || _alt,
        ctrl: ctrl || _ctrl,
        shift: shift || _shift,
        command: command || _win,
      );
    } catch (error) {
      debugPrint('Violet shortcut key failed ($name): $error');
    }
  }

  /// 立即清空本地锁定态，并逐个尽力发送抬起事件；单键失败不会阻断其余按键释放
  Future<List<String>> releaseAll(VioletSendKeyCallback onSendKey) async {
    final labels = lockedLabels;
    final keysToRelease = <String>[
      if (_ctrl) 'VK_CONTROL',
      if (_alt) 'VK_MENU',
      if (_shift) 'VK_SHIFT',
      if (_win) 'Meta',
    ];
    if (keysToRelease.isEmpty) return const [];
    _ctrl = _alt = _shift = _win = false;
    notifyListeners();
    for (final key in keysToRelease) {
      try {
        await onSendKey(
          name: key,
          down: false,
          press: false,
          alt: false,
          ctrl: false,
          shift: false,
          command: false,
        );
      } catch (error) {
        debugPrint('Violet modifier release failed ($key): $error');
      }
    }
    return labels;
  }
}

/// UU远程风格连接中过渡遮罩（取代原版纯灰背景）
class VioletRemoteConnectingOverlay extends StatelessWidget {
  const VioletRemoteConnectingOverlay({
    super.key,
    required this.peerId,
    required this.onCancel,
  });

  final String peerId;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final p = VioletPalette.dark;
    return Positioned.fill(
      child: Container(
        color: p.background,
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: p.accentGradient,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: p.accent.withOpacity(0.35),
                      blurRadius: 32,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.desktop_windows_rounded,
                  color: Colors.white,
                  size: 38,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                formatID(peerId),
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(p.accentHover),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '正在建立加密远控画面通道…',
                    style: TextStyle(color: p.textMuted, fontSize: 13.5),
                  ),
                ],
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: OutlinedButton.icon(
                  onPressed: onCancel,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: p.surfaceElevated,
                    foregroundColor: p.textPrimary,
                    side: BorderSide(color: p.borderSubtle),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 12),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('取消连接'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// UU远程风格悬浮快捷组合键条（修饰键锁 + 高频一键组合键 + 软键盘入口）
class VioletRemoteShortcutBar extends StatefulWidget {
  const VioletRemoteShortcutBar({
    super.key,
    required this.onSendKey,
    required this.onOpenSoftKeyboard,
    required this.onClose,
    this.onSendCtrlAltDel,
    this.controller,
    this.onHaptic,
  });

  factory VioletRemoteShortcutBar.forFfi({
    Key? key,
    required FFI ffi,
    required VoidCallback onOpenSoftKeyboard,
    required VoidCallback onClose,
    VioletShortcutController? controller,
    VoidCallback? onHaptic,
  }) {
    return VioletRemoteShortcutBar(
      key: key,
      controller: controller,
      onHaptic: onHaptic ?? () => HapticFeedback.selectionClick(),
      onSendKey: ({
        required String name,
        bool down = false,
        bool press = true,
        bool alt = false,
        bool ctrl = false,
        bool shift = false,
        bool command = false,
      }) =>
          sendVioletKeyToFfi(
        ffi,
        name: name,
        down: down,
        press: press,
        alt: alt,
        ctrl: ctrl,
        shift: shift,
        command: command,
      ),
      onSendCtrlAltDel: () => bind.sessionCtrlAltDel(sessionId: ffi.sessionId),
      onOpenSoftKeyboard: onOpenSoftKeyboard,
      onClose: onClose,
    );
  }

  final VioletSendKeyCallback onSendKey;
  final VoidCallback onOpenSoftKeyboard;
  final VoidCallback onClose;
  final VoidCallback? onSendCtrlAltDel;
  final VioletShortcutController? controller;
  final VoidCallback? onHaptic;

  @override
  State<VioletRemoteShortcutBar> createState() =>
      _VioletRemoteShortcutBarState();
}

class _VioletRemoteShortcutBarState extends State<VioletRemoteShortcutBar> {
  late VioletShortcutController _controller;
  late bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? VioletShortcutController();
    _controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant VioletRemoteShortcutBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_onControllerChanged);
      if (_ownsController) {
        _controller.dispose();
      }
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? VioletShortcutController();
      _controller.addListener(_onControllerChanged);
    }
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _haptic() => widget.onHaptic?.call();

  Future<void> _toggleModifier(String mod) async {
    _haptic();
    await _controller.toggleModifier(mod, widget.onSendKey);
  }

  Future<void> _releaseAllModifiers() async {
    if (!_controller.hasLockedModifiers) return;
    _haptic();
    await _controller.releaseAll(widget.onSendKey);
  }

  Future<void> _pressKey(
    String name, {
    bool alt = false,
    bool ctrl = false,
    bool shift = false,
    bool command = false,
  }) async {
    _haptic();
    await _controller.pressKey(
      name,
      widget.onSendKey,
      alt: alt,
      ctrl: ctrl,
      shift: shift,
      command: command,
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      if (_controller.hasLockedModifiers) {
        _controller.releaseAll(widget.onSendKey);
      }
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletPalette.dark;
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        top: false,
        child: Container(
          key: const ValueKey('violet-remote-shortcut-bar'),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xEC171621),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.42),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-mod-ctrl'),
                        label: 'Ctrl',
                        active: _controller.ctrl,
                        palette: p,
                        onTap: () => _toggleModifier('ctrl'),
                      ),
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-mod-alt'),
                        label: 'Alt',
                        active: _controller.alt,
                        palette: p,
                        onTap: () => _toggleModifier('alt'),
                      ),
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-mod-shift'),
                        label: 'Shift',
                        active: _controller.shift,
                        palette: p,
                        onTap: () => _toggleModifier('shift'),
                      ),
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-mod-win'),
                        label: 'Win',
                        active: _controller.win,
                        palette: p,
                        onTap: () => _toggleModifier('win'),
                      ),
                      if (_controller.hasLockedModifiers)
                        _ShortcutKeyChip(
                          key: const ValueKey('shortcut-release-all'),
                          label: '松开',
                          highlightColor: p.statusWarning,
                          palette: p,
                          onTap: _releaseAllModifiers,
                        ),
                      Container(
                        width: 1,
                        height: 18,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        color: Colors.white.withOpacity(0.14),
                      ),
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-key-esc'),
                        label: 'Esc',
                        palette: p,
                        onTap: () => _pressKey('VK_ESCAPE'),
                      ),
                      _ShortcutKeyChip(
                        label: 'Tab',
                        palette: p,
                        onTap: () => _pressKey('VK_TAB'),
                      ),
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-combo-alt-tab'),
                        label: 'Alt+Tab',
                        palette: p,
                        onTap: () => _pressKey('VK_TAB', alt: true),
                      ),
                      _ShortcutKeyChip(
                        label: '桌面',
                        palette: p,
                        onTap: () => _pressKey('VK_D', command: true),
                      ),
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-combo-copy'),
                        label: '复制',
                        palette: p,
                        onTap: () => _pressKey('VK_C', ctrl: true),
                      ),
                      _ShortcutKeyChip(
                        key: const ValueKey('shortcut-combo-paste'),
                        label: '粘贴',
                        palette: p,
                        onTap: () => _pressKey('VK_V', ctrl: true),
                      ),
                      _ShortcutKeyChip(
                        label: '撤销',
                        palette: p,
                        onTap: () => _pressKey('VK_Z', ctrl: true),
                      ),
                      _ShortcutKeyChip(
                        label: '全选',
                        palette: p,
                        onTap: () => _pressKey('VK_A', ctrl: true),
                      ),
                      _ShortcutKeyChip(
                        label: 'Alt+F4',
                        palette: p,
                        onTap: () => _pressKey('VK_F4', alt: true),
                      ),
                      _ShortcutKeyChip(
                        label: 'F5',
                        palette: p,
                        onTap: () => _pressKey('VK_F5'),
                      ),
                      _ShortcutKeyChip(
                        label: 'Del',
                        palette: p,
                        onTap: () => _pressKey('VK_DELETE'),
                      ),
                      _ShortcutKeyChip(
                        label: 'Enter',
                        palette: p,
                        onTap: () => _pressKey('VK_ENTER'),
                      ),
                      _ShortcutKeyChip(
                        label: '←',
                        palette: p,
                        onTap: () => _pressKey('VK_LEFT'),
                      ),
                      _ShortcutKeyChip(
                        label: '↑',
                        palette: p,
                        onTap: () => _pressKey('VK_UP'),
                      ),
                      _ShortcutKeyChip(
                        label: '↓',
                        palette: p,
                        onTap: () => _pressKey('VK_DOWN'),
                      ),
                      _ShortcutKeyChip(
                        label: '→',
                        palette: p,
                        onTap: () => _pressKey('VK_RIGHT'),
                      ),
                      if (widget.onSendCtrlAltDel != null)
                        _ShortcutKeyChip(
                          label: 'Ctrl+Alt+Del',
                          palette: p,
                          onTap: widget.onSendCtrlAltDel!,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: '系统键盘',
                constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                padding: EdgeInsets.zero,
                onPressed: widget.onOpenSoftKeyboard,
                icon: Icon(Icons.keyboard_rounded, color: p.accentHover, size: 19),
              ),
              IconButton(
                key: const ValueKey('shortcut-bar-close'),
                tooltip: '收起快捷栏',
                constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                padding: EdgeInsets.zero,
                onPressed: () async {
                  await _releaseAllModifiers();
                  widget.onClose();
                },
                icon: Icon(Icons.close_rounded, color: p.textMuted, size: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutKeyChip extends StatelessWidget {
  const _ShortcutKeyChip({
    super.key,
    required this.label,
    required this.palette,
    required this.onTap,
    this.active = false,
    this.highlightColor,
  });

  final String label;
  final VioletPalette palette;
  final VoidCallback onTap;
  final bool active;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final bgColor = active
        ? palette.accent
        : (highlightColor != null
            ? highlightColor!.withOpacity(0.18)
            : palette.surfaceElevated);
    final borderColor = active
        ? palette.accentHover
        : (highlightColor != null
            ? highlightColor!.withOpacity(0.65)
            : Colors.white.withOpacity(0.10));
    final fgColor = active
        ? Colors.white
        : (highlightColor ?? palette.textPrimary);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: fgColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// UU远程风格手势操作指南弹窗
Future<void> showVioletGestureGuideDialog(BuildContext context) {
  final p = VioletTheme.palette(context);
  const items = [
    ('单指滑动', '相对移动远端指针（默认固定线性速度，可选动态加速）'),
    ('单指轻拍 / 双击', '零延迟左键单击 / 快速左键双击'),
    ('单指短按 180ms 拖动', '按住左键拖拽窗口或框选文字'),
    ('三指直接拖移', '三指按住直接拖拽，全部抬起释放左键'),
    ('双指平行滑动', 'macOS 自然方向滚轮 + 平滑惯性'),
    ('双指张合捏合', '自由缩放与平移远端画面（对标 UU远程）'),
    ('双指轻拍', '触发鼠标右键菜单'),
    ('三指左右快扫', '远端窗口快速切换（Alt + Tab / 反向切窗）'),
  ];

  return showVioletDialog<void>(
    context,
    icon: Icons.touch_app_rounded,
    title: '触控板手势指南（对标 UU远程）',
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (gesture, desc) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 6, right: 10),
                    decoration: BoxDecoration(
                      color: p.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          gesture,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          desc,
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    actions: [
      ElevatedButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('知道了'),
      ),
    ],
  );
}

/// UU远程风格底部磨砂控制面板（全面替代原版 showOptions 弹窗与 showActions 菜单）
Future<void> showVioletRemoteControlSheet(
  BuildContext context, {
  required String peerId,
  required FFI ffi,
  required bool shortcutBarVisible,
  required VoidCallback onToggleControlMode,
  required VoidCallback onToggleShortcutBar,
  required VoidCallback onOpenKeyboard,
  required VoidCallback onDisconnect,
  required VoidCallback onOpenLegacyActions,
  VioletRemoteOrientationMode orientationMode =
      VioletRemoteOrientationMode.landscape,
  ValueChanged<VioletRemoteOrientationMode>? onChangeOrientationMode,
  VoidCallback? onOpenSidebarSettings,
  Offset? revealOrigin,
  List<String> lockedModifierLabels = const [],
  VoidCallback? onReleaseAllKeys,
}) async {
  final viewStyleRadios = await toolbarViewStyle(context, peerId, ffi);
  final imageQualityRadios = await toolbarImageQuality(context, peerId, ffi);
  final codecRadios = await toolbarCodec(context, peerId, ffi);
  final displayToggles = await toolbarDisplayToggle(context, peerId, ffi);

  if (!context.mounted) return;

  final p = VioletTheme.palette(context);
  var currentViewStyle =
      viewStyleRadios.isNotEmpty ? viewStyleRadios.first.groupValue : '';
  var currentQuality =
      imageQualityRadios.isNotEmpty ? imageQualityRadios.first.groupValue : '';
  var currentCodec = codecRadios.isNotEmpty ? codecRadios.first.groupValue : '';
  var savedSpeed =
      int.tryParse(bind.mainGetLocalOption(key: kKeyTrackpadSpeed)) ??
          kDefaultTrackpadSpeed;
  savedSpeed = savedSpeed.clamp(50, 250);
  var accelerationEnabled =
      bind.mainGetLocalOption(key: kKeyTrackpadAcceleration) == 'Y';
  var currentOrientationMode = orientationMode;
  var canvasLocked = ffi.canvasModel.locked;

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭控制面板',
    barrierColor: Colors.black.withOpacity(0.46),
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (dialogCtx, _, __) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final pi = ffi.ffiModel.pi;
          final isTouchMode = ffi.ffiModel.touchMode;
          final peerTitle =
              pi.hostname.isNotEmpty ? pi.hostname : formatID(peerId);
          final screenSize = MediaQuery.of(ctx).size;
          final isWide = screenSize.width >= 600;
          // 横屏 / 宽屏下控制在屏幕宽度一半以内，保留左右视野看远端画面
          final sheetMaxWidth = isWide
              ? (screenSize.width * 0.48).clamp(320.0, 420.0).toDouble()
              : screenSize.width;

          return SafeArea(
            top: false,
            child: Align(
              alignment: isWide ? Alignment.center : Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: sheetMaxWidth,
                  maxHeight: screenSize.height * 0.84,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    margin: isWide
                        ? const EdgeInsets.symmetric(vertical: 12)
                        : EdgeInsets.zero,
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: isWide
                          ? BorderRadius.circular(24)
                          : const BorderRadius.vertical(
                              top: Radius.circular(24)),
                      border: isWide
                          ? Border.all(color: p.borderSubtle)
                          : null,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.42),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: p.textMuted.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: p.accentGradient,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.desktop_windows_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                peerTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'ID: ${formatID(peerId)} · ${isTouchMode ? "触屏直控" : "触控板指针"}',
                                style:
                                    TextStyle(color: p.textMuted, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: p.statusOffline,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            onDisconnect();
                          },
                          child: const Text('断开'),
                        ),
                      ],
                    ),
                    if (lockedModifierLabels.isNotEmpty &&
                        onReleaseAllKeys != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: p.statusWarning.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: p.statusWarning.withOpacity(0.42),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.lock_clock_rounded,
                                size: 17, color: p.statusWarning),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '已锁定：${lockedModifierLabels.join(' + ')}',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                onReleaseAllKeys();
                                Navigator.of(ctx).pop();
                              },
                              child: const Text('松开全部'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (pi.displays.length > 1 &&
                        pi.currentDisplay != kAllDisplayValue) ...[
                      const SizedBox(height: 16),
                      _SheetSectionTitle(title: '显示器切换', palette: p),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < pi.displays.length; i++)
                            _ChoicePill(
                              label: '显示器 ${i + 1}',
                              selected: i == pi.currentDisplay,
                              palette: p,
                              onTap: () {
                                if (i == pi.currentDisplay) return;
                                openMonitorInTheSameTab(i, ffi, pi);
                                Navigator.of(ctx).pop();
                              },
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    _SheetSectionTitle(title: '操控方式与画布', palette: p),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ChoiceSegment(
                              label: '触控板指针',
                              icon: Icons.mouse_rounded,
                              selected: !isTouchMode,
                              palette: p,
                              onTap: () {
                                if (isTouchMode) {
                                  onToggleControlMode();
                                  setSheetState(() {});
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ChoiceSegment(
                              label: '触屏直控',
                              icon: Icons.touch_app_rounded,
                              selected: isTouchMode,
                              palette: p,
                              onTap: () {
                                if (!isTouchMode) {
                                  onToggleControlMode();
                                  setSheetState(() {});
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          '指针灵敏度',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '$savedSpeed%',
                          style: TextStyle(
                            color: p.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderTheme.of(ctx).copyWith(
                        activeTrackColor: p.accent,
                        inactiveTrackColor: p.surfaceElevated,
                        thumbColor: Colors.white,
                        trackHeight: 4,
                      ),
                      child: Slider(
                        min: 50,
                        max: 250,
                        divisions: 20,
                        value: savedSpeed.toDouble(),
                        onChanged: (v) async {
                          final rounded = v.round();
                          setSheetState(() => savedSpeed = rounded);
                          await bind.mainSetLocalOption(
                            key: kKeyTrackpadSpeed,
                            value: rounded.toString(),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          '指针移动方式',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          accelerationEnabled ? 'S 型加速' : '固定线性',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _ChoiceSegment(
                              label: '固定速度',
                              icon: Icons.linear_scale_rounded,
                              selected: !accelerationEnabled,
                              palette: p,
                              onTap: () async {
                                if (!accelerationEnabled) return;
                                setSheetState(
                                    () => accelerationEnabled = false);
                                await bind.mainSetLocalOption(
                                  key: kKeyTrackpadAcceleration,
                                  value: 'N',
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ChoiceSegment(
                              label: '动态加速',
                              icon: Icons.speed_rounded,
                              selected: accelerationEnabled,
                              palette: p,
                              onTap: () async {
                                if (accelerationEnabled) return;
                                setSheetState(() => accelerationEnabled = true);
                                await bind.mainSetLocalOption(
                                  key: kKeyTrackpadAcceleration,
                                  value: 'Y',
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onChangeOrientationMode != null) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Text(
                            '屏幕方向',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            currentOrientationMode ==
                                    VioletRemoteOrientationMode.auto
                                ? '跟随手机陀螺仪'
                                : currentOrientationMode.label,
                            style: TextStyle(
                              color: p.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            for (final mode
                                in VioletRemoteOrientationMode.values) ...[
                              Expanded(
                                child: _ChoiceSegment(
                                  label: mode.shortLabel,
                                  icon: mode.icon,
                                  selected: currentOrientationMode == mode,
                                  palette: p,
                                  onTap: () {
                                    if (currentOrientationMode == mode) return;
                                    setSheetState(
                                        () => currentOrientationMode = mode);
                                    onChangeOrientationMode(mode);
                                  },
                                ),
                              ),
                              if (mode !=
                                  VioletRemoteOrientationMode.values.last)
                                const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              ffi.canvasModel.reset();
                              Navigator.of(ctx).pop();
                            },
                            icon: const Icon(Icons.fit_screen_rounded, size: 17),
                            label: const Text('还原缩放'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              canvasLocked = !canvasLocked;
                              ffi.canvasModel.setLocked(canvasLocked);
                              setSheetState(() {});
                            },
                            icon: Icon(
                              canvasLocked
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              size: 17,
                              color: canvasLocked ? p.accent : null,
                            ),
                            label: Text(canvasLocked ? '已锁定画布' : '锁定画布'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _SheetSectionTitle(title: '快捷工具', palette: p),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 9,
                      crossAxisSpacing: 9,
                      childAspectRatio: 1.25,
                      children: [
                        _ToolTile(
                          icon: Icons.keyboard_command_key_rounded,
                          label: shortcutBarVisible ? '隐藏组合键' : '组合键条',
                          selected: shortcutBarVisible,
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onToggleShortcutBar();
                          },
                        ),
                        _ToolTile(
                          icon: Icons.keyboard_rounded,
                          label: '系统键盘',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onOpenKeyboard();
                          },
                        ),
                        _ToolTile(
                          icon: Icons.view_carousel_outlined,
                          label: '任务视图',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            sendVioletKeyToFfi(ffi,
                                name: 'VK_TAB', command: true);
                          },
                        ),
                        _ToolTile(
                          icon: Icons.admin_panel_settings_outlined,
                          label: 'Ctrl+Alt+Del',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            bind.sessionCtrlAltDel(sessionId: ffi.sessionId);
                          },
                        ),
                        _ToolTile(
                          icon: Icons.lock_outline_rounded,
                          label: '锁屏远端',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            bind.sessionLockScreen(sessionId: ffi.sessionId);
                          },
                        ),
                        _ToolTile(
                          icon: Icons.touch_app_outlined,
                          label: '手势指南',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            showVioletGestureGuideDialog(context);
                          },
                        ),
                        _ToolTile(
                          icon: Icons.desktop_windows_outlined,
                          label: '回到桌面',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            sendVioletKeyToFfi(ffi,
                                name: 'VK_D', command: true);
                          },
                        ),
                        if (onOpenSidebarSettings != null)
                          _ToolTile(
                            key: const ValueKey('violet-panel-sidebar-settings'),
                            icon: Icons.view_sidebar_rounded,
                            label: '侧边栏设置',
                            palette: p,
                            onTap: () {
                              Navigator.of(ctx).pop();
                              onOpenSidebarSettings();
                            },
                          ),
                        _ToolTile(
                          icon: Icons.more_horiz_rounded,
                          label: '更多动作',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onOpenLegacyActions();
                          },
                        ),
                      ],
                    ),
                    if (imageQualityRadios.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _SheetSectionTitle(title: '画面清晰度', palette: p),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in imageQualityRadios)
                            _ChoicePill(
                              label: _extractText(item.child, item.value),
                              selected: currentQuality == item.value,
                              palette: p,
                              onTap: item.onChanged == null
                                  ? null
                                  : () {
                                      item.onChanged?.call(item.value);
                                      setSheetState(
                                          () => currentQuality = item.value);
                                    },
                            ),
                        ],
                      ),
                    ],
                    if (viewStyleRadios.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _SheetSectionTitle(title: '画面比例', palette: p),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in viewStyleRadios)
                            _ChoicePill(
                              label: _extractText(item.child, item.value),
                              selected: currentViewStyle == item.value,
                              palette: p,
                              onTap: item.onChanged == null
                                  ? null
                                  : () {
                                      item.onChanged?.call(item.value);
                                      setSheetState(
                                          () => currentViewStyle = item.value);
                                    },
                            ),
                        ],
                      ),
                    ],
                    if (codecRadios.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _SheetSectionTitle(title: '编解码格式', palette: p),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in codecRadios)
                            _ChoicePill(
                              label: _extractText(item.child, item.value),
                              selected: currentCodec == item.value,
                              palette: p,
                              onTap: item.onChanged == null
                                  ? null
                                  : () {
                                      item.onChanged?.call(item.value);
                                      setSheetState(
                                          () => currentCodec = item.value);
                                    },
                            ),
                        ],
                      ),
                    ],
                    if (displayToggles.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _SheetSectionTitle(title: '显示与音频开关', palette: p),
                      const SizedBox(height: 6),
                      for (final toggle in displayToggles)
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: DefaultTextStyle(
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            child: toggle.child,
                          ),
                          value: toggle.value,
                          onChanged: toggle.onChanged == null
                              ? null
                              : (v) {
                                  toggle.onChanged?.call(v);
                                  Navigator.of(ctx).pop();
                                },
                        ),
                    ],
                  ],
                ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final size = MediaQuery.of(ctx).size;
      final origin = revealOrigin ?? Offset(size.width / 2, size.height / 2);
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return _RippleRevealTransition(
        animation: curved,
        origin: origin,
        rippleColor: p.accent,
        child: child,
      );
    },
  );
}

String _extractText(Widget widget, String fallback) {
  if (widget is Text && widget.data != null && widget.data!.isNotEmpty) {
    return widget.data!;
  }
  return fallback;
}

/// 水波纹圆形扩散展开动效：以点击按钮的坐标为圆心向外涟漪展开，关闭时反向收拢。
class _RippleRevealTransition extends StatelessWidget {
  const _RippleRevealTransition({
    required this.animation,
    required this.origin,
    required this.rippleColor,
    required this.child,
  });

  final Animation<double> animation;
  final Offset origin;
  final Color rippleColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, cachedChild) {
        final t = animation.value.clamp(0.0, 1.0).toDouble();
        final size = MediaQuery.of(context).size;
        final dx = math.max(origin.dx, size.width - origin.dx);
        final dy = math.max(origin.dy, size.height - origin.dy);
        final maxRadius = math.sqrt(dx * dx + dy * dy);
        final radius = maxRadius * t;

        return Stack(
          fit: StackFit.expand,
          children: [
            ClipPath(
              clipper: _CircleRevealClipper(origin: origin, radius: radius),
              child: Opacity(
                opacity: (t * 1.4).clamp(0.0, 1.0).toDouble(),
                child: cachedChild,
              ),
            ),
            if (t > 0.01 && t < 0.99)
              IgnorePointer(
                child: CustomPaint(
                  painter: _WaterRippleRingPainter(
                    origin: origin,
                    radius: radius,
                    progress: t,
                    color: rippleColor,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CircleRevealClipper extends CustomClipper<Path> {
  const _CircleRevealClipper({required this.origin, required this.radius});

  final Offset origin;
  final double radius;

  @override
  Path getClip(Size size) {
    return Path()
      ..addOval(Rect.fromCircle(center: origin, radius: radius));
  }

  @override
  bool shouldReclip(covariant _CircleRevealClipper oldClipper) {
    return oldClipper.origin != origin || oldClipper.radius != radius;
  }
}

class _WaterRippleRingPainter extends CustomPainter {
  const _WaterRippleRingPainter({
    required this.origin,
    required this.radius,
    required this.progress,
    required this.color,
  });

  final Offset origin;
  final double radius;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1.0 - progress).clamp(0.0, 1.0).toDouble();
    final outerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0 * fade + 0.8
      ..color = color.withOpacity(0.55 * fade);
    canvas.drawCircle(origin, radius, outerPaint);

    if (radius > 28) {
      final innerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * fade
        ..color = Colors.white.withOpacity(0.32 * fade);
      canvas.drawCircle(origin, radius - 22, innerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaterRippleRingPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.progress != progress ||
        oldDelegate.origin != origin;
  }
}

class _SheetSectionTitle extends StatelessWidget {
  const _SheetSectionTitle({required this.title, required this.palette});

  final String title;
  final VioletPalette palette;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        color: palette.textMuted,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ChoiceSegment extends StatelessWidget {
  const _ChoiceSegment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VioletPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          gradient: selected ? palette.accentGradient : null,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 16, color: selected ? Colors.white : palette.textMuted),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Colors.white : palette.textMuted,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VioletPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(VioletTheme.pillRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? palette.accentSoft : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(VioletTheme.pillRadius),
          border: Border.all(
            color: selected
                ? palette.accent.withOpacity(0.85)
                : palette.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? palette.accent : palette.textPrimary,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({
    super.key,
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VioletPalette palette;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? palette.accentSoft : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.accent : palette.borderSubtle,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? palette.accent : palette.textPrimary,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? palette.accent : palette.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
