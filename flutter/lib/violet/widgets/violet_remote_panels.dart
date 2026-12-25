import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/common/widgets/toolbar.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/mobile/widgets/android_trackpad_region.dart';
import 'package:flutter_hbb/mobile/widgets/capsule_sidebar.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/services/violet_orientation_controller.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_hbb/violet/widgets/violet_connection_hud.dart';
import 'package:flutter_hbb/violet/widgets/violet_floating_mouse_buttons.dart';
import 'package:flutter_hbb/violet/widgets/violet_key_mapping_layer.dart';
import 'package:get/get.dart';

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

/// 连接中过渡遮罩（取代原版纯灰背景）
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

/// 悬浮快捷组合键条（修饰键锁 + 高频一键组合键 + 软键盘入口）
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

/// 手势操作指南弹窗
Future<void> showVioletGestureGuideDialog(BuildContext context) {
  final p = VioletTheme.palette(context);
  const items = [
    ('双指平行上下/左右滑', '自然方向滚轮 + 惯性（触屏直控与触控板通用，规避三指截屏）'),
    ('双指反向张合捏合', '缩放与平移远端画面；锁定画布后所有双指滑动均用于滚轮滚动'),
    ('双指轻拍', '触发鼠标右键菜单'),
    ('触屏直控 · 单指', '轻拍左键、双击左键、长按右键、按住拖动'),
    ('触控板 · 单指', '相对移动指针（默认固定线性速度，可选动态加速）、短按 180ms 拖动'),
    ('触控板 · 三指', '三指按住拖拽；三指快速左右轻扫切换远端窗口（Alt + Tab）'),
  ];

  return showVioletDialog<void>(
    context,
    icon: Icons.touch_app_rounded,
    title: '手势与指针指南',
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

/// 贴边窄抽屉控制面板：从点击图标所在的一侧滑出，无水波纹遮挡画面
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
  CapsuleSidebarEdge? anchorEdge,
  Offset? revealOrigin,
  bool showMouseButtons = false,
  ValueChanged<bool>? onToggleShowMouseButtons,
  VoidCallback? onEditMouseButtons,
  VoidCallback? onResetMouseButtons,
  bool showConnectionHud = true,
  ValueChanged<bool>? onToggleConnectionHud,
  bool keyMappingEnabled = false,
  VioletKeyMappingConfig? keyMappingConfig,
  ValueChanged<bool>? onToggleKeyMapping,
  ValueChanged<String>? onSelectKeyMappingProfile,
  VoidCallback? onEditKeyMapping,
  VoidCallback? onOpenKeyMappingJson,
  VoidCallback? onOpenFileTransfer,
  VoidCallback? onSendClipboardText,
  VoidCallback? onOpenMoreActions,
  List<String> lockedModifierLabels = const [],
  VoidCallback? onReleaseAllKeys,
}) async {
  final viewStyleRadios = await toolbarViewStyle(context, peerId, ffi);
  final imageQualityRadios = await toolbarImageQuality(context, peerId, ffi);
  final codecRadios = await toolbarCodec(context, peerId, ffi);
  final rawDisplayToggles = await toolbarDisplayToggle(context, peerId, ffi);
  final viewModeLabel = translate('View Mode');
  final displayToggles = rawDisplayToggles.where((toggle) {
    if (toggle.actionId == kShortcutActionToggleMute ||
        toggle.actionId == kShortcutActionToggleQualityMonitor) {
      return false;
    }
    if (_extractText(toggle.child, '') == viewModeLabel) {
      return false;
    }
    return true;
  }).toList(growable: false);

  if (!context.mounted) return;

  final p = VioletTheme.palette(context);
  final screenWidth = MediaQuery.of(context).size.width;
  final resolvedEdge = anchorEdge ??
      (revealOrigin != null && revealOrigin.dx < screenWidth / 2
          ? CapsuleSidebarEdge.left
          : CapsuleSidebarEdge.right);
  final dockLeft = resolvedEdge == CapsuleSidebarEdge.left;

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
  var touchMultiTouchEnabled =
      bind.mainGetLocalOption(key: kKeyVioletTouchMultiTouch) != 'N';
  var showVirtualMouse = ffi.ffiModel.virtualMouseMode.showVirtualMouse;
  var currentShowMouseButtons = showMouseButtons;
  var currentShowConnectionHud = showConnectionHud;
  var currentKeyMappingEnabled = keyMappingEnabled;
  var currentKeyMappingProfileId = keyMappingConfig?.activeProfileId ?? 'office';
  var currentOrientationMode = orientationMode;
  var canvasLocked = ffi.canvasModel.locked;
  var audioMuted = bind.sessionGetToggleOptionSync(
    sessionId: ffi.sessionId,
    arg: 'disable-audio',
  );
  var viewOnly = ffi.ffiModel.viewOnly;

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭控制面板',
    barrierColor: Colors.black.withOpacity(0.32),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogCtx, _, __) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final pi = ffi.ffiModel.pi;
          final isTouchMode = ffi.ffiModel.touchMode;
          final peerTitle =
              pi.hostname.isNotEmpty ? pi.hostname : formatID(peerId);
          final screenSize = MediaQuery.of(ctx).size;
          final isWide = screenSize.width >= 600;
          // 贴边窄抽屉：横屏控制在约三分之一屏宽以内（248~296dp），留足远端画面视野
          final sheetWidth = isWide
              ? (screenSize.width * 0.33).clamp(248.0, 296.0).toDouble()
              : (screenSize.width * 0.76).clamp(248.0, 296.0).toDouble();
          final drawerRadius = dockLeft
              ? const BorderRadius.horizontal(right: Radius.circular(20))
              : const BorderRadius.horizontal(left: Radius.circular(20));

          return SafeArea(
            top: false,
            bottom: false,
            left: dockLeft,
            right: !dockLeft,
            child: Align(
              alignment:
                  dockLeft ? Alignment.centerLeft : Alignment.centerRight,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: sheetWidth,
                  maxWidth: sheetWidth,
                  maxHeight: screenSize.height,
                ),
                child: Material(
                  key: const ValueKey('violet-remote-control-drawer'),
                  color: Colors.transparent,
                  child: Container(
                    decoration: BoxDecoration(
                      color: p.surface.withOpacity(0.97),
                      borderRadius: drawerRadius,
                      border: Border(
                        top: BorderSide(color: p.borderSubtle),
                        bottom: BorderSide(color: p.borderSubtle),
                        left: dockLeft
                            ? BorderSide.none
                            : BorderSide(color: p.borderSubtle),
                        right: dockLeft
                            ? BorderSide(color: p.borderSubtle)
                            : BorderSide.none,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.42),
                          blurRadius: 22,
                          offset: Offset(dockLeft ? 6 : -6, 0),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            gradient: p.accentGradient,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.desktop_windows_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 9),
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
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${formatID(peerId)} · ${isTouchMode ? "触屏" : "触控板"}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          height: 30,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: p.statusOffline,
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 11),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              onDisconnect();
                            },
                            child: const Text('断开'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    VioletConnectionStatusPill(
                      snapshot: VioletConnectionSnapshot.fromFfi(peerId, ffi),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          if (onChangeOrientationMode != null) ...[
                            _QuickSquareAction(
                              icon: currentOrientationMode.icon,
                              label: currentOrientationMode.shortLabel,
                              active: currentOrientationMode ==
                                  VioletRemoteOrientationMode.auto,
                              palette: p,
                              onTap: () {
                                final next = currentOrientationMode.next;
                                setSheetState(
                                    () => currentOrientationMode = next);
                                onChangeOrientationMode(next);
                              },
                            ),
                            const SizedBox(width: 7),
                          ],
                          _QuickSquareAction(
                            icon: audioMuted
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            label: '远端音频',
                            active: !audioMuted,
                            palette: p,
                            onTap: () async {
                              await bind.sessionToggleOption(
                                sessionId: ffi.sessionId,
                                value: 'disable-audio',
                              );
                              audioMuted = bind.sessionGetToggleOptionSync(
                                sessionId: ffi.sessionId,
                                arg: 'disable-audio',
                              );
                              setSheetState(() {});
                            },
                          ),
                          const SizedBox(width: 7),
                          _QuickSquareAction(
                            icon: Icons.visibility_outlined,
                            label: '只读观看',
                            active: viewOnly,
                            palette: p,
                            onTap: () async {
                              await bind.sessionToggleOption(
                                sessionId: ffi.sessionId,
                                value: kOptionToggleViewOnly,
                              );
                              viewOnly = !viewOnly;
                              ffi.ffiModel.setViewOnly(peerId, viewOnly);
                              setSheetState(() {});
                            },
                          ),
                          const SizedBox(width: 7),
                          _QuickSquareAction(
                            icon: canvasLocked
                                ? Icons.lock_rounded
                                : Icons.lock_open_rounded,
                            label: canvasLocked ? '已锁画布' : '锁画布',
                            active: canvasLocked,
                            palette: p,
                            onTap: () {
                              canvasLocked = !canvasLocked;
                              ffi.canvasModel.setLocked(canvasLocked);
                              setSheetState(() {});
                            },
                          ),
                          if (onToggleConnectionHud != null) ...[
                            const SizedBox(width: 7),
                            _QuickSquareAction(
                              key: const ValueKey('violet-toggle-connection-hud'),
                              icon: Icons.speed_rounded,
                              label: '状态浮标',
                              active: currentShowConnectionHud,
                              palette: p,
                              onTap: () async {
                                final next = !currentShowConnectionHud;
                                setSheetState(
                                    () => currentShowConnectionHud = next);
                                await bind.mainSetLocalOption(
                                  key: kKeyVioletShowConnectionHud,
                                  value: next ? 'Y' : 'N',
                                );
                                onToggleConnectionHud(next);
                              },
                            ),
                          ],
                        ],
                      ),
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
                    const SizedBox(height: 14),
                    _SheetSectionTitle(title: '操控方式', palette: p),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.borderSubtle),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            child: Row(
                              children: [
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
                                const SizedBox(width: 5),
                                Expanded(
                                  child: _ChoiceSegment(
                                    label: '触摸板指针',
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
                              ],
                            ),
                          ),
                          Divider(height: 1, color: p.borderSubtle),
                          if (isTouchMode) ...[
                            _DrawerSwitchRow(
                              key: const ValueKey('violet-toggle-multitouch'),
                              title: '多点触控模式',
                              subtitle: '双指同向滚动、反向缩放、双指轻拍右键',
                              value: touchMultiTouchEnabled,
                              palette: p,
                              onChanged: (next) async {
                                setSheetState(
                                    () => touchMultiTouchEnabled = next);
                                await bind.mainSetLocalOption(
                                  key: kKeyVioletTouchMultiTouch,
                                  value: next ? 'Y' : 'N',
                                );
                              },
                            ),
                            if (!ffi.ffiModel.isPeerAndroid) ...[
                              Divider(height: 1, color: p.borderSubtle),
                              _DrawerSwitchRow(
                                key: const ValueKey(
                                    'violet-toggle-virtual-mouse'),
                                title: '虚拟鼠标',
                                subtitle: '显示悬浮虚拟鼠标辅助点按与滚轮',
                                value: showVirtualMouse,
                                palette: p,
                                onChanged: (next) async {
                                  if (showVirtualMouse == next) return;
                                  await ffi.ffiModel.virtualMouseMode
                                      .toggleVirtualMouse();
                                  showVirtualMouse = ffi.ffiModel
                                      .virtualMouseMode.showVirtualMouse;
                                  setSheetState(() {});
                                },
                              ),
                            ],
                          ] else ...[
                            _DrawerSwitchRow(
                              key: const ValueKey(
                                  'violet-toggle-mouse-buttons'),
                              title: '悬浮鼠键',
                              subtitle: '在屏幕摆放左/右/中键与滚轮条（长按拖动）',
                              value: currentShowMouseButtons,
                              palette: p,
                              onChanged: (next) async {
                                setSheetState(
                                    () => currentShowMouseButtons = next);
                                await bind.mainSetLocalOption(
                                  key: kKeyVioletShowMouseButtons,
                                  value: next ? 'Y' : 'N',
                                );
                                onToggleShowMouseButtons?.call(next);
                              },
                            ),
                            if (currentShowMouseButtons &&
                                (onEditMouseButtons != null ||
                                    onResetMouseButtons != null)) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 0, 10, 10),
                                child: Row(
                                  children: [
                                    if (onEditMouseButtons != null)
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          key: const ValueKey(
                                              'violet-mouse-buttons-edit'),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 6),
                                            minimumSize: const Size(0, 32),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            textStyle:
                                                const TextStyle(fontSize: 11.5),
                                          ),
                                          onPressed: () {
                                            Navigator.of(ctx).pop();
                                            onEditMouseButtons();
                                          },
                                          icon: const Icon(
                                              Icons.open_with_rounded,
                                              size: 14),
                                          label: const Text('调整位置'),
                                        ),
                                      ),
                                    if (onEditMouseButtons != null &&
                                        onResetMouseButtons != null)
                                      const SizedBox(width: 8),
                                    if (onResetMouseButtons != null)
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          key: const ValueKey(
                                              'violet-mouse-buttons-reset'),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 6),
                                            minimumSize: const Size(0, 32),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            textStyle:
                                                const TextStyle(fontSize: 11.5),
                                          ),
                                          onPressed: () {
                                            onResetMouseButtons();
                                            showVioletToast(ctx, '已恢复默认按键位置');
                                          },
                                          icon: const Icon(Icons.restore_rounded,
                                              size: 14),
                                          label: const Text('重置位置'),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                    if (!isTouchMode) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            '指针灵敏度',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$savedSpeed%',
                            style: TextStyle(
                              color: p.accent,
                              fontSize: 12.5,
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
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '指针移动方式',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            accelerationEnabled ? 'S 型加速' : '固定线性',
                            style: TextStyle(
                              color: p.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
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
                            const SizedBox(width: 4),
                            Expanded(
                              child: _ChoiceSegment(
                                label: '动态加速',
                                icon: Icons.speed_rounded,
                                selected: accelerationEnabled,
                                palette: p,
                                onTap: () async {
                                  if (accelerationEnabled) return;
                                  setSheetState(
                                      () => accelerationEnabled = true);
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
                    ],
                    if (onToggleKeyMapping != null &&
                        !ffi.ffiModel.viewOnly &&
                        ffi.ffiModel.keyboard) ...[
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.borderSubtle),
                        ),
                        child: Column(
                          children: [
                            _DrawerSwitchRow(
                              key: const ValueKey('violet-toggle-key-mapping'),
                              title: '悬浮快捷键',
                              subtitle: '与双侧边栏共存 · 可自定义办公/终端热键',
                              value: currentKeyMappingEnabled,
                              palette: p,
                              onChanged: (next) async {
                                setSheetState(
                                    () => currentKeyMappingEnabled = next);
                                await bind.mainSetLocalOption(
                                  key: kKeyVioletKeyMappingEnabled,
                                  value: next ? 'Y' : 'N',
                                );
                                onToggleKeyMapping(next);
                              },
                            ),
                            if (currentKeyMappingEnabled &&
                                keyMappingConfig != null) ...[
                              Divider(height: 1, color: p.borderSubtle),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 8, 10, 8),
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final preset
                                        in keyMappingConfig.profiles)
                                      _ChoicePill(
                                        label: preset.name,
                                        selected: preset.id ==
                                            currentKeyMappingProfileId,
                                        palette: p,
                                        onTap: () {
                                          setSheetState(() =>
                                              currentKeyMappingProfileId =
                                                  preset.id);
                                          onSelectKeyMappingProfile
                                              ?.call(preset.id);
                                        },
                                      ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 0, 10, 10),
                                child: Row(
                                  children: [
                                    if (onEditKeyMapping != null)
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          key: const ValueKey(
                                              'violet-keymap-drawer-edit'),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 6),
                                            minimumSize: const Size(0, 32),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            textStyle:
                                                const TextStyle(fontSize: 11.5),
                                          ),
                                          onPressed: () {
                                            Navigator.of(ctx).pop();
                                            onEditKeyMapping();
                                          },
                                          icon: const Icon(Icons.edit_rounded,
                                              size: 14),
                                          label: const Text('编辑布局'),
                                        ),
                                      ),
                                    if (onEditKeyMapping != null &&
                                        onOpenKeyMappingJson != null)
                                      const SizedBox(width: 8),
                                    if (onOpenKeyMappingJson != null)
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          key: const ValueKey(
                                              'violet-keymap-drawer-json'),
                                          style: OutlinedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 6),
                                            minimumSize: const Size(0, 32),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            textStyle:
                                                const TextStyle(fontSize: 11.5),
                                          ),
                                          onPressed: () {
                                            Navigator.of(ctx).pop();
                                            onOpenKeyMappingJson();
                                          },
                                          icon: const Icon(
                                              Icons.data_object_rounded,
                                              size: 14),
                                          label: const Text('导入导出'),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 7),
                          minimumSize: const Size(0, 34),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () {
                          ffi.canvasModel.reset();
                          Navigator.of(ctx).pop();
                        },
                        icon: const Icon(Icons.fit_screen_rounded, size: 15),
                        label: const Text('还原画面缩放'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SheetSectionTitle(title: '快捷工具', palette: p),
                    const SizedBox(height: 8),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 7,
                      crossAxisSpacing: 7,
                      childAspectRatio: 1.16,
                      children: [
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
                          icon: Icons.keyboard_command_key_rounded,
                          label: shortcutBarVisible ? '隐藏组合键' : '组合键条',
                          selected: shortcutBarVisible,
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onToggleShortcutBar();
                          },
                        ),
                        if (onOpenFileTransfer != null)
                          _ToolTile(
                            key: const ValueKey('violet-panel-file-transfer'),
                            icon: Icons.folder_copy_outlined,
                            label: '文件传输',
                            palette: p,
                            onTap: () {
                              Navigator.of(ctx).pop();
                              onOpenFileTransfer();
                            },
                          ),
                        if (onSendClipboardText != null)
                          _ToolTile(
                            key: const ValueKey('violet-panel-send-clipboard'),
                            icon: Icons.content_paste_go_rounded,
                            label: '发剪贴板',
                            palette: p,
                            onTap: () {
                              Navigator.of(ctx).pop();
                              onSendClipboardText();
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
                          icon: Icons.desktop_windows_outlined,
                          label: '回到桌面',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            sendVioletKeyToFfi(ffi,
                                name: 'VK_D', command: true);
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
                          key: const ValueKey('violet-panel-more-actions'),
                          icon: Icons.more_horiz_rounded,
                          label: '更多动作',
                          palette: p,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            if (onOpenMoreActions != null) {
                              onOpenMoreActions();
                            } else {
                              onOpenLegacyActions();
                            }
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
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final beginOffset =
          dockLeft ? const Offset(-0.28, 0) : const Offset(0.28, 0);
      return SlideTransition(
        position: Tween<Offset>(begin: beginOffset, end: Offset.zero)
            .animate(curved),
        child: FadeTransition(
          opacity: curved,
          child: child,
        ),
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

/// Violet 风格的会话更多动作表，取代原版白底 PopupMenu，剔除聊天与语音通话等冗余项
Future<void> showVioletMoreActionsSheet(
  BuildContext context, {
  required String peerId,
  required FFI ffi,
  VoidCallback? onOpenFileTransfer,
  VoidCallback? onSendClipboardText,
}) async {
  final p = VioletTheme.palette(context);
  final ffiModel = ffi.ffiModel;
  final pi = ffiModel.pi;
  final perms = ffiModel.permissions;
  final sessionId = ffi.sessionId;
  final isDefaultConn = ffi.connType == ConnType.defaultConn;
  final privacyState = PrivacyModeState.find(peerId);
  final privacyMenus = toolbarPrivacyMode(privacyState, context, peerId, ffi);

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: p.textMuted.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '更多远控动作',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (pi.version.isNotEmpty)
              ListTile(
                leading: Icon(Icons.refresh_rounded, color: p.accent),
                title: Text('刷新远端画面', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  sessionRefreshVideo(sessionId, pi);
                },
              ),
            if (onOpenFileTransfer != null)
              ListTile(
                leading: Icon(Icons.folder_copy_outlined, color: p.accent),
                title: Text('文件传输', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onOpenFileTransfer();
                },
              ),
            if (onSendClipboardText != null)
              ListTile(
                leading: Icon(Icons.content_paste_go_rounded, color: p.accent),
                title:
                    Text('将手机剪贴板输入远端', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onSendClipboardText();
                },
              ),
            if (bind.mainGetLocalOption(key: kOptionHideRecordingButton) !=
                    'Y' &&
                (ffi.recordingModel.start || perms['recording'] != false))
              ListTile(
                leading: Icon(
                  ffi.recordingModel.start
                      ? Icons.stop_circle_outlined
                      : Icons.videocam_outlined,
                  color: ffi.recordingModel.start ? p.statusOffline : p.accent,
                ),
                title: Text(
                  ffi.recordingModel.start ? '停止会话录屏' : '开始会话录屏',
                  style: TextStyle(color: p.textPrimary),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ffi.recordingModel.toggle();
                },
              ),
            for (final pm in privacyMenus)
              ListTile(
                leading: Icon(
                  pm.value
                      ? Icons.visibility_off_rounded
                      : Icons.shield_outlined,
                  color: pm.value ? p.accent : p.textMuted,
                ),
                title: DefaultTextStyle(
                  style: TextStyle(color: p.textPrimary, fontSize: 14.5),
                  child: pm.child,
                ),
                trailing: Icon(
                  pm.value
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  size: 19,
                  color: pm.value ? p.accent : p.textMuted,
                ),
                onTap: pm.onChanged == null
                    ? null
                    : () {
                        Navigator.of(ctx).pop();
                        pm.onChanged!(!pm.value);
                      },
              ),
            if (isDefaultConn &&
                ffiModel.keyboard &&
                perms['block_input'] != false &&
                pi.platform == kPeerPlatformWindows)
              Obx(() {
                final blockInput = BlockInputState.find(peerId);
                return ListTile(
                  leading: Icon(
                    blockInput.value
                        ? Icons.lock_open_rounded
                        : Icons.do_not_touch_outlined,
                    color: p.accent,
                  ),
                  title: Text(
                    blockInput.value ? '恢复远端键鼠输入' : '锁定远端键鼠输入',
                    style: TextStyle(color: p.textPrimary),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    bind.sessionToggleOption(
                      sessionId: sessionId,
                      value: '${blockInput.value ? 'un' : ''}block-input',
                    );
                    blockInput.value = !blockInput.value;
                  },
                );
              }),
            if (isDefaultConn &&
                perms['keyboard'] != false &&
                ffi.elevationModel.showRequestMenu)
              ListTile(
                leading: Icon(Icons.admin_panel_settings_outlined,
                    color: p.accent),
                title: Text('请求管理员权限', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showRequestElevationDialog(sessionId, ffi.dialogManager);
                },
              ),
            if (isDefaultConn &&
                perms['restart'] != false &&
                (pi.platform == kPeerPlatformLinux ||
                    pi.platform == kPeerPlatformWindows ||
                    pi.platform == kPeerPlatformMacOS))
              ListTile(
                leading:
                    Icon(Icons.restart_alt_rounded, color: p.statusWarning),
                title: Text('重启远端设备', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showRestartRemoteDevice(
                      pi, peerId, sessionId, ffi.dialogManager);
                },
              ),
            ListTile(
              leading: Icon(Icons.fingerprint_rounded, color: p.textMuted),
              title: Text('复制安全指纹', style: TextStyle(color: p.textPrimary)),
              onTap: () {
                Navigator.of(ctx).pop();
                onCopyFingerprint(FingerprintState.find(peerId).value);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _QuickSquareAction extends StatelessWidget {
  const _QuickSquareAction({
    super.key,
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VioletPalette palette;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 58,
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: active ? palette.accent : palette.surfaceElevated,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: active
                ? palette.accentHover
                : palette.borderSubtle,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: active ? Colors.white : palette.textPrimary,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: active ? Colors.white : palette.textPrimary,
                  fontSize: 10.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerSwitchRow extends StatelessWidget {
  const _DrawerSwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.palette,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final VioletPalette palette;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 12.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textMuted,
                    fontSize: 10.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Transform.scale(
            scale: 0.84,
            child: Switch(
              value: value,
              activeColor: Colors.white,
              activeTrackColor: palette.accent,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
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
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          gradient: selected ? palette.accentGradient : null,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 14, color: selected ? Colors.white : palette.textMuted),
            const SizedBox(width: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected ? Colors.white : palette.textMuted,
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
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
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? palette.accent : palette.textPrimary,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: selected ? palette.accent : palette.textPrimary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
