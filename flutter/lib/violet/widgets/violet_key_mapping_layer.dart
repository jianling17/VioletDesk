import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_hbb/violet/widgets/violet_remote_panels.dart';

const String kKeyVioletKeyMappingEnabled = 'violet-key-mapping-enabled';
const String kKeyVioletKeyMappingStore = 'violet-key-mapping-store-v1';

enum VioletMappedKeySize { small, medium, large }

extension VioletMappedKeySizeX on VioletMappedKeySize {
  double get diameter {
    switch (this) {
      case VioletMappedKeySize.small:
        return 42;
      case VioletMappedKeySize.medium:
        return 50;
      case VioletMappedKeySize.large:
        return 58;
    }
  }

  String get label {
    switch (this) {
      case VioletMappedKeySize.small:
        return '紧凑';
      case VioletMappedKeySize.medium:
        return '标准';
      case VioletMappedKeySize.large:
        return '大号';
    }
  }
}

@immutable
class VioletMappedKey {
  const VioletMappedKey({
    required this.id,
    required this.label,
    required this.keyName,
    required this.xFraction,
    required this.yFraction,
    this.ctrl = false,
    this.alt = false,
    this.shift = false,
    this.command = false,
    this.size = VioletMappedKeySize.medium,
  });

  final String id;
  final String label;
  final String keyName;
  final double xFraction;
  final double yFraction;
  final bool ctrl;
  final bool alt;
  final bool shift;
  final bool command;
  final VioletMappedKeySize size;

  bool get hasModifiers => ctrl || alt || shift || command;

  String get comboSummary {
    final parts = <String>[
      if (ctrl) 'Ctrl',
      if (alt) 'Alt',
      if (shift) 'Shift',
      if (command) 'Win',
      keyName.replaceFirst('VK_', ''),
    ];
    return parts.join('+');
  }

  VioletMappedKey copyWith({
    String? id,
    String? label,
    String? keyName,
    double? xFraction,
    double? yFraction,
    bool? ctrl,
    bool? alt,
    bool? shift,
    bool? command,
    VioletMappedKeySize? size,
  }) {
    return VioletMappedKey(
      id: id ?? this.id,
      label: label ?? this.label,
      keyName: keyName ?? this.keyName,
      xFraction: (xFraction ?? this.xFraction).clamp(0.05, 0.95).toDouble(),
      yFraction: (yFraction ?? this.yFraction).clamp(0.09, 0.92).toDouble(),
      ctrl: ctrl ?? this.ctrl,
      alt: alt ?? this.alt,
      shift: shift ?? this.shift,
      command: command ?? this.command,
      size: size ?? this.size,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'keyName': keyName,
        'x': double.parse(xFraction.toStringAsFixed(4)),
        'y': double.parse(yFraction.toStringAsFixed(4)),
        if (ctrl) 'ctrl': true,
        if (alt) 'alt': true,
        if (shift) 'shift': true,
        if (command) 'command': true,
        'size': size.name,
      };

  static VioletMappedKey? fromJson(Map<String, dynamic> map) {
    final id = map['id'];
    final label = map['label'];
    final keyName = map['keyName'];
    final x = map['x'];
    final y = map['y'];
    if (id is! String ||
        id.trim().isEmpty ||
        label is! String ||
        label.trim().isEmpty ||
        keyName is! String ||
        keyName.trim().isEmpty ||
        x is! num ||
        y is! num) {
      return null;
    }
    final rawSize = map['size'] is String ? map['size'] as String : 'medium';
    final size = VioletMappedKeySize.values.firstWhere(
      (s) => s.name == rawSize,
      orElse: () => VioletMappedKeySize.medium,
    );
    return VioletMappedKey(
      id: id.trim(),
      label: label.trim(),
      keyName: keyName.trim(),
      xFraction: x.toDouble().clamp(0.05, 0.95).toDouble(),
      yFraction: y.toDouble().clamp(0.09, 0.92).toDouble(),
      ctrl: map['ctrl'] == true,
      alt: map['alt'] == true,
      shift: map['shift'] == true,
      command: map['command'] == true,
      size: size,
    );
  }
}

@immutable
class VioletKeyMapProfile {
  const VioletKeyMapProfile({
    required this.id,
    required this.name,
    required this.keys,
  });

  final String id;
  final String name;
  final List<VioletMappedKey> keys;

  VioletKeyMapProfile copyWith({
    String? id,
    String? name,
    List<VioletMappedKey>? keys,
  }) {
    return VioletKeyMapProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      keys: keys ?? this.keys,
    );
  }

  Map<String, dynamic> toJson() => {
        'version': 1,
        'id': id,
        'name': name,
        'keys': keys.map((k) => k.toJson()).toList(growable: false),
      };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  static VioletKeyMapProfile? fromJson(Map<String, dynamic> map) {
    final id = map['id'];
    final name = map['name'];
    final rawKeys = map['keys'];
    if (id is! String ||
        id.trim().isEmpty ||
        name is! String ||
        name.trim().isEmpty ||
        rawKeys is! List) {
      return null;
    }
    final parsedKeys = <VioletMappedKey>[];
    final seenIds = <String>{};
    for (final item in rawKeys) {
      if (item is! Map) continue;
      final key = VioletMappedKey.fromJson(Map<String, dynamic>.from(item));
      if (key != null && seenIds.add(key.id)) {
        parsedKeys.add(key);
      }
    }
    return VioletKeyMapProfile(
      id: id.trim(),
      name: name.trim(),
      keys: parsedKeys,
    );
  }

  static VioletKeyMapProfile? tryParseJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }
}

@immutable
class VioletKeyMappingConfig {
  const VioletKeyMappingConfig({
    required this.activeProfileId,
    required this.profiles,
  });

  final String activeProfileId;
  final List<VioletKeyMapProfile> profiles;

  VioletKeyMapProfile get activeProfile {
    for (final p in profiles) {
      if (p.id == activeProfileId) return p;
    }
    return profiles.isNotEmpty ? profiles.first : defaultProfiles().first;
  }

  VioletKeyMappingConfig withActiveProfile(String profileId) {
    return VioletKeyMappingConfig(
      activeProfileId: profileId,
      profiles: profiles,
    );
  }

  VioletKeyMappingConfig upsertProfile(VioletKeyMapProfile next) {
    final updated = <VioletKeyMapProfile>[];
    var replaced = false;
    for (final p in profiles) {
      if (p.id == next.id) {
        updated.add(next);
        replaced = true;
      } else {
        updated.add(p);
      }
    }
    if (!replaced) updated.add(next);
    return VioletKeyMappingConfig(
      activeProfileId: next.id,
      profiles: updated,
    );
  }

  Map<String, dynamic> toJson() => {
        'activeProfileId': activeProfileId,
        'profiles': profiles.map((p) => p.toJson()).toList(growable: false),
      };

  static List<VioletKeyMapProfile> defaultProfiles() => const [
        VioletKeyMapProfile(
          id: 'office',
          name: '日常办公',
          keys: [
            VioletMappedKey(
              id: 'office-esc',
              label: 'Esc',
              keyName: 'VK_ESCAPE',
              xFraction: 0.14,
              yFraction: 0.24,
            ),
            VioletMappedKey(
              id: 'office-undo',
              label: '撤销',
              keyName: 'VK_Z',
              ctrl: true,
              xFraction: 0.14,
              yFraction: 0.42,
            ),
            VioletMappedKey(
              id: 'office-copy',
              label: '复制',
              keyName: 'VK_C',
              ctrl: true,
              xFraction: 0.14,
              yFraction: 0.58,
            ),
            VioletMappedKey(
              id: 'office-paste',
              label: '粘贴',
              keyName: 'VK_V',
              ctrl: true,
              xFraction: 0.14,
              yFraction: 0.74,
            ),
            VioletMappedKey(
              id: 'office-back',
              label: '退格',
              keyName: 'VK_BACK',
              xFraction: 0.86,
              yFraction: 0.34,
            ),
            VioletMappedKey(
              id: 'office-enter',
              label: '回车',
              keyName: 'VK_RETURN',
              xFraction: 0.86,
              yFraction: 0.52,
            ),
            VioletMappedKey(
              id: 'office-desktop',
              label: '桌面',
              keyName: 'VK_D',
              command: true,
              xFraction: 0.86,
              yFraction: 0.70,
            ),
          ],
        ),
        VioletKeyMapProfile(
          id: 'terminal',
          name: '终端与代码',
          keys: [
            VioletMappedKey(
              id: 'term-esc',
              label: 'Esc',
              keyName: 'VK_ESCAPE',
              xFraction: 0.13,
              yFraction: 0.24,
            ),
            VioletMappedKey(
              id: 'term-tab',
              label: 'Tab',
              keyName: 'VK_TAB',
              xFraction: 0.13,
              yFraction: 0.42,
            ),
            VioletMappedKey(
              id: 'term-ctrl-c',
              label: 'Ctrl+C',
              keyName: 'VK_C',
              ctrl: true,
              xFraction: 0.13,
              yFraction: 0.62,
            ),
            VioletMappedKey(
              id: 'term-up',
              label: '↑',
              keyName: 'VK_UP',
              xFraction: 0.80,
              yFraction: 0.46,
              size: VioletMappedKeySize.small,
            ),
            VioletMappedKey(
              id: 'term-left',
              label: '←',
              keyName: 'VK_LEFT',
              xFraction: 0.72,
              yFraction: 0.60,
              size: VioletMappedKeySize.small,
            ),
            VioletMappedKey(
              id: 'term-down',
              label: '↓',
              keyName: 'VK_DOWN',
              xFraction: 0.80,
              yFraction: 0.74,
              size: VioletMappedKeySize.small,
            ),
            VioletMappedKey(
              id: 'term-right',
              label: '→',
              keyName: 'VK_RIGHT',
              xFraction: 0.88,
              yFraction: 0.60,
              size: VioletMappedKeySize.small,
            ),
            VioletMappedKey(
              id: 'term-enter',
              label: 'Enter',
              keyName: 'VK_RETURN',
              xFraction: 0.86,
              yFraction: 0.28,
            ),
          ],
        ),
        VioletKeyMapProfile(
          id: 'document',
          name: '文档与演示',
          keys: [
            VioletMappedKey(
              id: 'doc-pgup',
              label: '上页',
              keyName: 'VK_PRIOR',
              xFraction: 0.14,
              yFraction: 0.36,
            ),
            VioletMappedKey(
              id: 'doc-pgdn',
              label: '下页',
              keyName: 'VK_NEXT',
              xFraction: 0.14,
              yFraction: 0.58,
            ),
            VioletMappedKey(
              id: 'doc-f5',
              label: '播放',
              keyName: 'VK_F5',
              xFraction: 0.14,
              yFraction: 0.76,
            ),
            VioletMappedKey(
              id: 'doc-space',
              label: '空格',
              keyName: 'VK_SPACE',
              xFraction: 0.86,
              yFraction: 0.44,
              size: VioletMappedKeySize.large,
            ),
            VioletMappedKey(
              id: 'doc-esc',
              label: 'Esc',
              keyName: 'VK_ESCAPE',
              xFraction: 0.86,
              yFraction: 0.68,
            ),
          ],
        ),
      ];

  static VioletKeyMappingConfig defaults() {
    final list = defaultProfiles();
    return VioletKeyMappingConfig(
      activeProfileId: list.first.id,
      profiles: list,
    );
  }

  static VioletKeyMappingConfig decode(String raw) {
    if (raw.trim().isEmpty) return defaults();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return defaults();
      final rawProfiles = decoded['profiles'];
      if (rawProfiles is! List) return defaults();
      final profiles = <VioletKeyMapProfile>[];
      final seen = <String>{};
      for (final item in rawProfiles) {
        if (item is! Map) continue;
        final profile =
            VioletKeyMapProfile.fromJson(Map<String, dynamic>.from(item));
        if (profile != null && seen.add(profile.id)) {
          profiles.add(profile);
        }
      }
      if (profiles.isEmpty) return defaults();
      final activeId = decoded['activeProfileId'] is String
          ? decoded['activeProfileId'] as String
          : profiles.first.id;
      return VioletKeyMappingConfig(
        activeProfileId: profiles.any((p) => p.id == activeId)
            ? activeId
            : profiles.first.id,
        profiles: profiles,
      );
    } catch (_) {
      return defaults();
    }
  }
}

class VioletKeyMappingStore {
  static VioletKeyMappingConfig load() {
    try {
      final raw = bind.mainGetLocalOption(key: kKeyVioletKeyMappingStore);
      return VioletKeyMappingConfig.decode(raw);
    } catch (_) {
      return VioletKeyMappingConfig.defaults();
    }
  }

  static Future<void> save(VioletKeyMappingConfig config) async {
    try {
      await bind.mainSetLocalOption(
        key: kKeyVioletKeyMappingStore,
        value: jsonEncode(config.toJson()),
      );
    } catch (error) {
      debugPrint('VioletKeyMappingStore save failed: $error');
    }
  }

  static VioletKeyMapProfile defaultProfileForId(String id) {
    for (final p in VioletKeyMappingConfig.defaultProfiles()) {
      if (p.id == id) return p;
    }
    return VioletKeyMappingConfig.defaultProfiles().first;
  }
}

/// 远控画面上的自定义悬浮快捷键层（与双侧边栏、悬浮鼠键共存）
class VioletKeyMappingLayer extends StatefulWidget {
  const VioletKeyMappingLayer({
    super.key,
    required this.visible,
    required this.editMode,
    required this.config,
    required this.onSendKey,
    required this.onConfigChanged,
    required this.onExitEditMode,
  });

  final bool visible;
  final bool editMode;
  final VioletKeyMappingConfig config;
  final VioletSendKeyCallback onSendKey;
  final ValueChanged<VioletKeyMappingConfig> onConfigChanged;
  final VoidCallback onExitEditMode;

  @override
  State<VioletKeyMappingLayer> createState() => VioletKeyMappingLayerState();
}

class VioletKeyMappingLayerState extends State<VioletKeyMappingLayer> {
  final Set<String> _heldKeyIds = {};
  final Map<String, String> _heldKeyNames = {};
  final Set<int> _activePointers = {};
  String? _draggingKeyId;
  int? _draggingPointerId;
  double? _dragXFraction;
  double? _dragYFraction;
  Timer? _longPressTimer;
  Offset? _pointerDownPos;

  VioletKeyMapProfile get _profile => widget.config.activeProfile;

  @override
  void didUpdateWidget(covariant VioletKeyMappingLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible && oldWidget.visible) {
      unawaited(releaseAllHeldKeys());
      _cancelDrag();
    }
    if (widget.editMode && !oldWidget.editMode) {
      unawaited(releaseAllHeldKeys());
    }
  }

  @override
  void dispose() {
    _cancelDrag();
    unawaited(releaseAllHeldKeys());
    super.dispose();
  }

  Future<void> releaseAllHeldKeys() async {
    if (_heldKeyNames.isEmpty) return;
    final toRelease = Map<String, String>.from(_heldKeyNames);
    _heldKeyIds.clear();
    _heldKeyNames.clear();
    if (mounted) setState(() {});
    for (final keyName in toRelease.values) {
      try {
        await widget.onSendKey(
          name: keyName,
          down: false,
          press: false,
        );
      } catch (_) {}
    }
  }

  void _cancelDrag() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _draggingKeyId = null;
    _draggingPointerId = null;
    _dragXFraction = null;
    _dragYFraction = null;
    _pointerDownPos = null;
  }

  void _updateKeyPosition(VioletMappedKey target, Offset delta, Size viewport) {
    if (viewport.width <= 0 || viewport.height <= 0) return;
    final currentX = _dragXFraction ?? target.xFraction;
    final currentY = _dragYFraction ?? target.yFraction;
    final nextX = (currentX + delta.dx / viewport.width).clamp(0.05, 0.95).toDouble();
    final nextY = (currentY + delta.dy / viewport.height).clamp(0.09, 0.92).toDouble();
    _dragXFraction = nextX;
    _dragYFraction = nextY;
    final nextKeys = _profile.keys.map((item) {
      if (item.id != target.id) return item;
      return item.copyWith(
        xFraction: nextX,
        yFraction: nextY,
      );
    }).toList(growable: false);
    widget.onConfigChanged(
      widget.config.upsertProfile(_profile.copyWith(keys: nextKeys)),
    );
  }

  void _deleteKey(String keyId) {
    final nextKeys =
        _profile.keys.where((item) => item.id != keyId).toList(growable: false);
    widget.onConfigChanged(
      widget.config.upsertProfile(_profile.copyWith(keys: nextKeys)),
    );
  }

  Future<void> _openAddKeyDialog() async {
    final created = await showVioletMappedKeyEditorDialog(context);
    if (!mounted || created == null) return;
    final nextKeys = [..._profile.keys, created];
    widget.onConfigChanged(
      widget.config.upsertProfile(_profile.copyWith(keys: nextKeys)),
    );
  }

  Future<void> _openJsonDialog() async {
    final imported = await showVioletKeyMapJsonDialog(
      context,
      profile: _profile,
    );
    if (!mounted || imported == null) return;
    widget.onConfigChanged(widget.config.upsertProfile(imported));
    showVioletToast(context, '已导入快捷键方案「${imported.name}」');
  }

  void _resetActiveProfile() {
    final preset = VioletKeyMappingStore.defaultProfileForId(_profile.id);
    widget.onConfigChanged(widget.config.upsertProfile(preset));
    showVioletToast(context, '已恢复「${preset.name}」默认布局');
  }

  void _cycleProfile() {
    final list = widget.config.profiles;
    if (list.length <= 1) return;
    final idx = list.indexWhere((p) => p.id == _profile.id);
    final next = list[(idx + 1) % list.length];
    widget.onConfigChanged(widget.config.withActiveProfile(next.id));
    showVioletToast(context, '已切换预设：${next.name}');
  }

  void _onKeyPointerDown(
    VioletMappedKey item,
    PointerDownEvent event,
  ) {
    _activePointers.add(event.pointer);
    if (_activePointers.length > 1) {
      _longPressTimer?.cancel();
      _longPressTimer = null;
    }

    if (widget.editMode) {
      setState(() {
        _draggingKeyId = item.id;
        _draggingPointerId = event.pointer;
        _dragXFraction = item.xFraction;
        _dragYFraction = item.yFraction;
      });
      return;
    }

    _pointerDownPos = event.position;
    if (_activePointers.length == 1) {
      _longPressTimer?.cancel();
      _longPressTimer = Timer(const Duration(milliseconds: 450), () {
        if (!mounted || _activePointers.length != 1) return;
        HapticFeedback.mediumImpact();
        if (_heldKeyIds.remove(item.id)) {
          final keyName = _heldKeyNames.remove(item.id);
          if (keyName != null) {
            unawaited(widget.onSendKey(name: keyName, down: false, press: false));
          }
        }
        setState(() {
          _draggingKeyId = item.id;
          _draggingPointerId = event.pointer;
          _dragXFraction = item.xFraction;
          _dragYFraction = item.yFraction;
        });
      });
    }

    HapticFeedback.selectionClick();
    if (item.hasModifiers) {
      setState(() => _heldKeyIds.add(item.id));
      unawaited(widget.onSendKey(
        name: item.keyName,
        down: false,
        press: true,
        ctrl: item.ctrl,
        alt: item.alt,
        shift: item.shift,
        command: item.command,
      ));
    } else {
      setState(() {
        _heldKeyIds.add(item.id);
        _heldKeyNames[item.id] = item.keyName;
      });
      unawaited(widget.onSendKey(
        name: item.keyName,
        down: true,
        press: false,
      ));
    }
  }

  void _onKeyPointerMove(
    VioletMappedKey item,
    PointerMoveEvent event,
    Size viewport,
  ) {
    if (_draggingKeyId == item.id && _draggingPointerId == event.pointer) {
      _updateKeyPosition(item, event.delta, viewport);
      return;
    }
    if (_pointerDownPos != null &&
        (event.position - _pointerDownPos!).distance > 12) {
      _longPressTimer?.cancel();
      _longPressTimer = null;
    }
  }

  void _onKeyPointerUpOrCancel(
    VioletMappedKey item,
    int pointer,
  ) {
    _activePointers.remove(pointer);
    _longPressTimer?.cancel();
    _longPressTimer = null;
    _pointerDownPos = null;

    if (_draggingKeyId == item.id && _draggingPointerId == pointer) {
      setState(() {
        _draggingKeyId = null;
        _draggingPointerId = null;
        _dragXFraction = null;
        _dragYFraction = null;
      });
      return;
    }

    final wasHeld = _heldKeyIds.remove(item.id);
    final heldName = _heldKeyNames.remove(item.id);
    if (wasHeld && mounted) {
      setState(() {});
    }
    if (heldName != null) {
      unawaited(widget.onSendKey(
        name: heldName,
        down: false,
        press: false,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();
    final p = VioletTheme.palette(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          key: const ValueKey('violet-key-mapping-layer'),
          children: [
            for (final item in _profile.keys)
              _buildKeyNode(context, item, viewport, p),
            if (widget.editMode)
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    key: const ValueKey('violet-key-mapping-edit-bar'),
                    margin: const EdgeInsets.only(top: 10, left: 12, right: 12),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: p.surface.withOpacity(0.96),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: p.accent.withOpacity(0.55)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.keyboard_alt_rounded,
                              size: 16, color: p.accentHover),
                          const SizedBox(width: 6),
                          Text(
                            '编辑「${_profile.name}」',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _EditBarChip(
                            key: const ValueKey('violet-keymap-add-btn'),
                            icon: Icons.add_rounded,
                            label: '加键',
                            palette: p,
                            onTap: _openAddKeyDialog,
                          ),
                          const SizedBox(width: 5),
                          _EditBarChip(
                            key: const ValueKey('violet-keymap-preset-btn'),
                            icon: Icons.layers_outlined,
                            label: '换预设',
                            palette: p,
                            onTap: _cycleProfile,
                          ),
                          const SizedBox(width: 5),
                          _EditBarChip(
                            key: const ValueKey('violet-keymap-json-btn'),
                            icon: Icons.data_object_rounded,
                            label: 'JSON',
                            palette: p,
                            onTap: _openJsonDialog,
                          ),
                          const SizedBox(width: 5),
                          _EditBarChip(
                            key: const ValueKey('violet-keymap-reset-btn'),
                            icon: Icons.restore_rounded,
                            label: '重置',
                            palette: p,
                            onTap: _resetActiveProfile,
                          ),
                          const SizedBox(width: 6),
                          ElevatedButton(
                            key: const ValueKey('violet-keymap-done-btn'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: widget.onExitEditMode,
                            child: const Text('完成'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildKeyNode(
    BuildContext context,
    VioletMappedKey item,
    Size viewport,
    VioletPalette p,
  ) {
    final diameter = item.size.diameter;
    final left = (item.xFraction * viewport.width - diameter / 2)
        .clamp(6.0, (viewport.width - diameter - 6.0).clamp(6.0, double.infinity));
    final top = (item.yFraction * viewport.height - diameter / 2)
        .clamp(6.0, (viewport.height - diameter - 6.0).clamp(6.0, double.infinity));
    final isActive = _heldKeyIds.contains(item.id);
    final isDragging = _draggingKeyId == item.id;

    return Positioned(
      left: left,
      top: top,
      width: diameter + (widget.editMode ? 10 : 0),
      height: diameter + (widget.editMode ? 10 : 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: widget.editMode ? 8 : 0,
            width: diameter,
            height: diameter,
            child: Listener(
              key: ValueKey('violet-mapped-key-${item.id}'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) => _onKeyPointerDown(item, e),
              onPointerMove: (e) => _onKeyPointerMove(item, e, viewport),
              onPointerUp: (e) => _onKeyPointerUpOrCancel(item, e.pointer),
              onPointerCancel: (e) => _onKeyPointerUpOrCancel(item, e.pointer),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 110),
                decoration: BoxDecoration(
                  color: isDragging
                      ? p.accent.withOpacity(0.42)
                      : (isActive
                          ? p.accent.withOpacity(0.86)
                          : p.surface.withOpacity(0.76)),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDragging || widget.editMode
                        ? p.accentHover
                        : (isActive
                            ? Colors.white.withOpacity(0.8)
                            : Colors.white.withOpacity(0.20)),
                    width: isDragging || widget.editMode ? 1.5 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.32),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: TextStyle(
                      color: isActive ? Colors.white : p.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (widget.editMode)
            Positioned(
              right: 0,
              top: 0,
              child: GestureDetector(
                key: ValueKey('violet-mapped-key-delete-${item.id}'),
                onTap: () => _deleteKey(item.id),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: p.statusOffline,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.surface, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditBarChip extends StatelessWidget {
  const _EditBarChip({
    super.key,
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VioletPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: palette.textPrimary),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const List<(String label, String keyName)> _kMappedKeyCatalog = [
  ('Esc', 'VK_ESCAPE'),
  ('Tab', 'VK_TAB'),
  ('Enter', 'VK_RETURN'),
  ('退格', 'VK_BACK'),
  ('空格', 'VK_SPACE'),
  ('Del', 'VK_DELETE'),
  ('上页', 'VK_PRIOR'),
  ('下页', 'VK_NEXT'),
  ('Home', 'VK_HOME'),
  ('End', 'VK_END'),
  ('↑', 'VK_UP'),
  ('↓', 'VK_DOWN'),
  ('←', 'VK_LEFT'),
  ('→', 'VK_RIGHT'),
  ('F5', 'VK_F5'),
  ('F11', 'VK_F11'),
  ('A', 'VK_A'),
  ('C', 'VK_C'),
  ('D', 'VK_D'),
  ('F', 'VK_F'),
  ('S', 'VK_S'),
  ('V', 'VK_V'),
  ('W', 'VK_W'),
  ('X', 'VK_X'),
  ('Z', 'VK_Z'),
];

Future<VioletMappedKey?> showVioletMappedKeyEditorDialog(BuildContext context) {
  return showDialog<VioletMappedKey>(
    context: context,
    builder: (_) => const _VioletMappedKeyEditorDialog(),
  );
}

class _VioletMappedKeyEditorDialog extends StatefulWidget {
  const _VioletMappedKeyEditorDialog();

  @override
  State<_VioletMappedKeyEditorDialog> createState() =>
      _VioletMappedKeyEditorDialogState();
}

class _VioletMappedKeyEditorDialogState
    extends State<_VioletMappedKeyEditorDialog> {
  final TextEditingController _labelCtrl = TextEditingController(text: '保存');
  String _selectedKeyName = 'VK_S';
  bool _ctrl = true;
  bool _alt = false;
  bool _shift = false;
  bool _command = false;
  VioletMappedKeySize _size = VioletMappedKeySize.medium;

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _labelCtrl.text.trim().isEmpty
        ? _selectedKeyName.replaceFirst('VK_', '')
        : _labelCtrl.text.trim();
    Navigator.of(context).pop(
      VioletMappedKey(
        id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
        label: label,
        keyName: _selectedKeyName,
        xFraction: 0.5,
        yFraction: 0.5,
        ctrl: _ctrl,
        alt: _alt,
        shift: _shift,
        command: _command,
        size: _size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VioletTheme.dialogRadius),
        side: BorderSide(color: p.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '新增悬浮快捷键',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('violet-keymap-label-input'),
                controller: _labelCtrl,
                maxLength: 8,
                decoration: const InputDecoration(
                  labelText: '按键显示文字',
                  hintText: '例如：保存 / 刷新 / Ctrl+W',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '修饰键（可选）',
                style: TextStyle(
                  color: p.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilterChip(
                    label: const Text('Ctrl'),
                    selected: _ctrl,
                    onSelected: (v) => setState(() => _ctrl = v),
                  ),
                  FilterChip(
                    label: const Text('Alt'),
                    selected: _alt,
                    onSelected: (v) => setState(() => _alt = v),
                  ),
                  FilterChip(
                    label: const Text('Shift'),
                    selected: _shift,
                    onSelected: (v) => setState(() => _shift = v),
                  ),
                  FilterChip(
                    label: const Text('Win'),
                    selected: _command,
                    onSelected: (v) => setState(() => _command = v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '主键',
                style: TextStyle(
                  color: p.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final entry in _kMappedKeyCatalog)
                    ChoiceChip(
                      label: Text(entry.$1),
                      selected: _selectedKeyName == entry.$2,
                      onSelected: (_) {
                        setState(() {
                          _selectedKeyName = entry.$2;
                          if (!_ctrl && !_alt && !_shift && !_command) {
                            _labelCtrl.text = entry.$1;
                          }
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '按键尺寸',
                style: TextStyle(
                  color: p.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final sz in VioletMappedKeySize.values)
                    ChoiceChip(
                      label: Text(sz.label),
                      selected: _size == sz,
                      onSelected: (_) => setState(() => _size = sz),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const ValueKey('violet-keymap-create-submit'),
                    onPressed: _submit,
                    child: const Text('添加到画布'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<VioletKeyMapProfile?> showVioletKeyMapJsonDialog(
  BuildContext context, {
  required VioletKeyMapProfile profile,
}) {
  return showDialog<VioletKeyMapProfile>(
    context: context,
    builder: (_) => _VioletKeyMapJsonDialog(profile: profile),
  );
}

class _VioletKeyMapJsonDialog extends StatefulWidget {
  const _VioletKeyMapJsonDialog({required this.profile});

  final VioletKeyMapProfile profile;

  @override
  State<_VioletKeyMapJsonDialog> createState() =>
      _VioletKeyMapJsonDialogState();
}

class _VioletKeyMapJsonDialogState extends State<_VioletKeyMapJsonDialog> {
  late final TextEditingController _jsonCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _jsonCtrl = TextEditingController(text: widget.profile.toPrettyJson());
  }

  @override
  void dispose() {
    _jsonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VioletTheme.dialogRadius),
        side: BorderSide(color: p.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '导入 / 导出快捷键方案',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '坐标按屏幕比例归一化保存，可直接复制到其他手机或平板导入复用。',
                style: TextStyle(color: p.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('violet-keymap-json-input'),
                controller: _jsonCtrl,
                maxLines: 8,
                style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _jsonCtrl.text));
                      showVioletToast(context, '已复制方案 JSON');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('复制导出'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  ElevatedButton(
                    key: const ValueKey('violet-keymap-json-import-btn'),
                    onPressed: () {
                      final parsed =
                          VioletKeyMapProfile.tryParseJson(_jsonCtrl.text);
                      if (parsed == null) {
                        setState(() => _error = 'JSON 格式无效，请检查 id / name / keys 字段');
                        return;
                      }
                      Navigator.of(context).pop(parsed);
                    },
                    child: const Text('导入应用'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
