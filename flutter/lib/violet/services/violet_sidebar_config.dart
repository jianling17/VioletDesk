import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/capsule_sidebar.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';

/// 本地持久化键：左右侧边栏自定义按钮与垂直位置（v2 默认右侧直达控制面板，键盘与还原移至左侧）。
const String kKeyVioletSidebarConfig = 'violet-sidebar-config-v2';

enum VioletSidebarActionId {
  close,
  panel,
  keyboard,
  controlMode,
  resetZoom,
  shortcuts,
  gestureGuide,
  orientation,
  mobileActions,
  more,
}

extension VioletSidebarActionIdX on VioletSidebarActionId {
  String get storageKey => name;

  String get label {
    switch (this) {
      case VioletSidebarActionId.close:
        return '断开连接';
      case VioletSidebarActionId.panel:
        return '控制面板';
      case VioletSidebarActionId.keyboard:
        return '系统键盘';
      case VioletSidebarActionId.controlMode:
        return '触控板 / 触屏切换';
      case VioletSidebarActionId.resetZoom:
        return '还原缩放';
      case VioletSidebarActionId.shortcuts:
        return '组合键条';
      case VioletSidebarActionId.gestureGuide:
        return '手势指南';
      case VioletSidebarActionId.orientation:
        return '横竖屏切换';
      case VioletSidebarActionId.mobileActions:
        return '安卓快捷键（被控为安卓时）';
      case VioletSidebarActionId.more:
        return '更多控制';
    }
  }

  String get shortDesc {
    switch (this) {
      case VioletSidebarActionId.close:
        return '立即结束当前远控会话';
      case VioletSidebarActionId.panel:
        return '打开设置、画质、方向与侧边栏管理（至少保留在一侧）';
      case VioletSidebarActionId.keyboard:
        return '呼出系统软键盘输入文字';
      case VioletSidebarActionId.controlMode:
        return '在相对触控板指针与直接触屏间切换';
      case VioletSidebarActionId.resetZoom:
        return '将画面缩放与平移重置为默认';
      case VioletSidebarActionId.shortcuts:
        return '打开悬浮 Ctrl / Alt / Win 组合键条';
      case VioletSidebarActionId.gestureGuide:
        return '查看双指/三指手势说明';
      case VioletSidebarActionId.orientation:
        return '循环切换横屏 / 竖屏 / 陀螺仪自动';
      case VioletSidebarActionId.mobileActions:
        return '远端为手机时显示返回/主页/多任务键';
      case VioletSidebarActionId.more:
        return '快捷打开完整远控面板';
    }
  }

  IconData get icon {
    switch (this) {
      case VioletSidebarActionId.close:
        return Icons.close_rounded;
      case VioletSidebarActionId.panel:
        return Icons.tune_rounded;
      case VioletSidebarActionId.keyboard:
        return Icons.keyboard_rounded;
      case VioletSidebarActionId.controlMode:
        return Icons.mouse_rounded;
      case VioletSidebarActionId.resetZoom:
        return Icons.fit_screen_rounded;
      case VioletSidebarActionId.shortcuts:
        return Icons.keyboard_command_key_rounded;
      case VioletSidebarActionId.gestureGuide:
        return Icons.help_outline_rounded;
      case VioletSidebarActionId.orientation:
        return Icons.screen_rotation_rounded;
      case VioletSidebarActionId.mobileActions:
        return Icons.build_rounded;
      case VioletSidebarActionId.more:
        return Icons.more_vert_rounded;
    }
  }

  static VioletSidebarActionId? fromStorageKey(String raw) {
    for (final value in VioletSidebarActionId.values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

enum VioletSidebarPlacement { left, hidden, right }

@immutable
class VioletSidebarConfig {
  const VioletSidebarConfig({
    required this.leftActions,
    required this.rightActions,
    this.leftYFraction = 0.5,
    this.rightYFraction = 0.5,
    this.rightDirectOpenPanel = true,
  });

  /// 默认配置：
  /// - 右侧边栏：仅保留「控制面板」把手，点击右侧三条杠直接弹出贴边控制面板（面板内已完整集成断开/触控/指针/键盘/还原等）
  /// - 左侧边栏：键盘、还原、组合键、手势、横竖屏、安卓键
  factory VioletSidebarConfig.defaults() {
    return const VioletSidebarConfig(
      rightActions: [
        VioletSidebarActionId.panel,
      ],
      leftActions: [
        VioletSidebarActionId.keyboard,
        VioletSidebarActionId.resetZoom,
        VioletSidebarActionId.shortcuts,
        VioletSidebarActionId.gestureGuide,
        VioletSidebarActionId.orientation,
        VioletSidebarActionId.mobileActions,
      ],
      leftYFraction: 0.5,
      rightYFraction: 0.5,
      rightDirectOpenPanel: true,
    );
  }

  final List<VioletSidebarActionId> leftActions;
  final List<VioletSidebarActionId> rightActions;
  final double leftYFraction;
  final double rightYFraction;
  final bool rightDirectOpenPanel;

  VioletSidebarPlacement placementOf(VioletSidebarActionId id) {
    if (leftActions.contains(id)) return VioletSidebarPlacement.left;
    if (rightActions.contains(id)) return VioletSidebarPlacement.right;
    return VioletSidebarPlacement.hidden;
  }

  VioletSidebarConfig withPlacement(
    VioletSidebarActionId id,
    VioletSidebarPlacement placement,
  ) {
    final nextLeft = List<VioletSidebarActionId>.from(leftActions)..remove(id);
    final nextRight = List<VioletSidebarActionId>.from(rightActions)..remove(id);
    switch (placement) {
      case VioletSidebarPlacement.left:
        nextLeft.add(id);
        break;
      case VioletSidebarPlacement.right:
        nextRight.add(id);
        break;
      case VioletSidebarPlacement.hidden:
        // 控制面板至少保留在一侧，避免用户把自己锁在设置外
        if (id == VioletSidebarActionId.panel) {
          return this;
        }
        break;
    }
    return VioletSidebarConfig(
      leftActions: List.unmodifiable(nextLeft),
      rightActions: List.unmodifiable(nextRight),
      leftYFraction: leftYFraction,
      rightYFraction: rightYFraction,
      rightDirectOpenPanel: rightDirectOpenPanel,
    );
  }

  VioletSidebarConfig withPositions({
    double? leftYFraction,
    double? rightYFraction,
  }) {
    return VioletSidebarConfig(
      leftActions: leftActions,
      rightActions: rightActions,
      leftYFraction:
          (leftYFraction ?? this.leftYFraction).clamp(0.0, 1.0).toDouble(),
      rightYFraction:
          (rightYFraction ?? this.rightYFraction).clamp(0.0, 1.0).toDouble(),
      rightDirectOpenPanel: rightDirectOpenPanel,
    );
  }

  VioletSidebarConfig withRightDirectOpenPanel(bool value) {
    return VioletSidebarConfig(
      leftActions: leftActions,
      rightActions: rightActions,
      leftYFraction: leftYFraction,
      rightYFraction: rightYFraction,
      rightDirectOpenPanel: value,
    );
  }

  Map<String, dynamic> toJson() => {
        'left': leftActions.map((e) => e.storageKey).toList(growable: false),
        'right': rightActions.map((e) => e.storageKey).toList(growable: false),
        'leftY': leftYFraction.clamp(0.0, 1.0).toDouble(),
        'rightY': rightYFraction.clamp(0.0, 1.0).toDouble(),
        'rightDirectPanel': rightDirectOpenPanel,
      };

  String encode() => jsonEncode(toJson());

  static VioletSidebarConfig decode(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return VioletSidebarConfig.defaults();
    }
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return VioletSidebarConfig.defaults();

      final seen = <VioletSidebarActionId>{};
      List<VioletSidebarActionId> parseList(dynamic input) {
        final out = <VioletSidebarActionId>[];
        if (input is List) {
          for (final item in input) {
            if (item is! String) continue;
            final id = VioletSidebarActionIdX.fromStorageKey(item);
            if (id != null && seen.add(id)) {
              out.add(id);
            }
          }
        }
        return out;
      }

      final left = parseList(map['left']);
      final right = parseList(map['right']);
      if (left.isEmpty && right.isEmpty) {
        return VioletSidebarConfig.defaults();
      }
      // 保证控制面板至少保留在一侧
      if (!left.contains(VioletSidebarActionId.panel) &&
          !right.contains(VioletSidebarActionId.panel)) {
        right.insert(
          right.isNotEmpty ? 1 : 0,
          VioletSidebarActionId.panel,
        );
      }

      double parseY(dynamic value) {
        if (value is num && value.isFinite) {
          return value.toDouble().clamp(0.0, 1.0).toDouble();
        }
        return 0.5;
      }

      return VioletSidebarConfig(
        leftActions: List.unmodifiable(left),
        rightActions: List.unmodifiable(right),
        leftYFraction: parseY(map['leftY']),
        rightYFraction: parseY(map['rightY']),
        rightDirectOpenPanel: map['rightDirectPanel'] is bool
            ? map['rightDirectPanel'] as bool
            : true,
      );
    } catch (_) {
      return VioletSidebarConfig.defaults();
    }
  }
}

class VioletSidebarConfigStore {
  static VioletSidebarConfig load() {
    try {
      return VioletSidebarConfig.decode(
        bind.mainGetLocalOption(key: kKeyVioletSidebarConfig),
      );
    } catch (_) {
      return VioletSidebarConfig.defaults();
    }
  }

  static Future<void> save(VioletSidebarConfig config) async {
    try {
      await bind.mainSetLocalOption(
        key: kKeyVioletSidebarConfig,
        value: config.encode(),
      );
    } catch (error) {
      debugPrint('save sidebar config failed: $error');
    }
  }
}

/// 侧边栏自定义设置贴边抽屉：自由决定每个功能放在左侧、隐藏还是放在右侧。
Future<void> showVioletSidebarSettingsSheet(
  BuildContext context, {
  required VioletSidebarConfig initialConfig,
  required ValueChanged<VioletSidebarConfig> onChanged,
  CapsuleSidebarEdge anchorEdge = CapsuleSidebarEdge.right,
}) async {
  var current = initialConfig;
  final p = VioletTheme.palette(context);
  final dockLeft = anchorEdge == CapsuleSidebarEdge.left;

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '关闭侧边栏设置',
    barrierColor: Colors.black.withOpacity(0.32),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (sheetCtx, _, __) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          void apply(VioletSidebarConfig next) {
            current = next;
            setSheetState(() {});
            onChanged(next);
          }

          final screenSize = MediaQuery.of(ctx).size;
          final isWide = screenSize.width >= 600;
          final sheetWidth = isWide
              ? (screenSize.width * 0.38).clamp(290.0, 340.0).toDouble()
              : (screenSize.width * 0.86).clamp(290.0, 360.0).toDouble();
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
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: p.accentSoft,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.view_sidebar_rounded,
                            size: 19,
                            color: p.accent,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '侧边栏设置',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '自由分配左右两侧功能，长按三条杠可上下拖动位置',
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '右侧把手直达控制面板',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 12.8,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '轻点右侧三条杠直接滑出右侧面板（长按可上下拖动）',
                                  style: TextStyle(
                                    color: p.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Transform.scale(
                            scale: 0.84,
                            child: Switch(
                              key: const ValueKey(
                                  'sidebar-cfg-right-direct-panel'),
                              value: current.rightDirectOpenPanel,
                              activeColor: Colors.white,
                              activeTrackColor: p.accent,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: (next) => apply(
                                current.withRightDirectOpenPanel(next),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: VioletSidebarActionId.values.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: p.borderSubtle,
                        ),
                        itemBuilder: (context, index) {
                          final action = VioletSidebarActionId.values[index];
                          final placement = current.placementOf(action);
                          final lockHide =
                              action == VioletSidebarActionId.panel;

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Icon(action.icon, size: 19, color: p.accent),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        action.label,
                                        style: TextStyle(
                                          color: p.textPrimary,
                                          fontSize: 13.8,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        action.shortDesc,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.textMuted,
                                          fontSize: 11.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _PlacementSelector(
                                  actionId: action,
                                  value: placement,
                                  hideDisabled: lockHide,
                                  palette: p,
                                  onSelect: (next) {
                                    if (next == placement) return;
                                    if (lockHide &&
                                        next == VioletSidebarPlacement.hidden) {
                                      showVioletToast(
                                        ctx,
                                        '控制面板至少需保留在一侧',
                                        isError: true,
                                      );
                                      return;
                                    }
                                    apply(current.withPlacement(action, next));
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const ValueKey('violet-sidebar-reset-pos'),
                            onPressed: () {
                              apply(current.withPositions(
                                leftYFraction: 0.5,
                                rightYFraction: 0.5,
                              ));
                              showVioletToast(ctx, '已将左右把手重置到居中位置');
                            },
                            icon: const Icon(Icons.vertical_align_center_rounded,
                                size: 16),
                            label: const Text('重置位置'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            key: const ValueKey('violet-sidebar-reset-default'),
                            onPressed: () {
                              apply(VioletSidebarConfig.defaults());
                              showVioletToast(ctx, '已恢复默认侧边栏布局');
                            },
                            icon: const Icon(Icons.restore_rounded, size: 16),
                            label: const Text('恢复默认'),
                          ),
                        ),
                      ],
                    ),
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

class _PlacementSelector extends StatelessWidget {
  const _PlacementSelector({
    required this.actionId,
    required this.value,
    required this.hideDisabled,
    required this.palette,
    required this.onSelect,
  });

  final VioletSidebarActionId actionId;
  final VioletSidebarPlacement value;
  final bool hideDisabled;
  final VioletPalette palette;
  final ValueChanged<VioletSidebarPlacement> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget seg(VioletSidebarPlacement pVal, String label,
        {bool disabled = false}) {
      final selected = value == pVal;
      return InkWell(
        key: ValueKey('sidebar-cfg-${actionId.name}-${pVal.name}'),
        onTap: () => onSelect(pVal),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? palette.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected
                  ? Colors.white
                  : (disabled
                      ? palette.textMuted.withOpacity(0.35)
                      : palette.textMuted),
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          seg(VioletSidebarPlacement.left, '左'),
          seg(VioletSidebarPlacement.hidden, '无', disabled: hideDisabled),
          seg(VioletSidebarPlacement.right, '右'),
        ],
      ),
    );
  }
}
