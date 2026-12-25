import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:get/get.dart';

const String kKeyVioletShowConnectionHud = 'violet-show-connection-hud';

@immutable
class VioletConnectionSnapshot {
  const VioletConnectionSnapshot({
    this.isDirect,
    this.isSecure,
    this.delayMs,
    this.fps,
    this.speed,
    this.codec,
    this.bitrateKb,
    this.streamType,
  });

  final bool? isDirect;
  final bool? isSecure;
  final int? delayMs;
  final String? fps;
  final String? speed;
  final String? codec;
  final String? bitrateKb;
  final String? streamType;

  String get routeLabel {
    if (isDirect == true) return '直连';
    if (isDirect == false) return '中继';
    return '已连接';
  }

  static VioletConnectionSnapshot fromFfi(String peerId, FFI ffi) {
    bool? isDirect;
    bool? isSecure;
    String? streamType;
    final tag = ConnectionTypeState.tag(peerId);
    if (Get.isRegistered<ConnectionType>(tag: tag)) {
      final ct = Get.find<ConnectionType>(tag: tag);
      if (ct.direct.value != kInvalidValueStr) {
        isDirect = ct.direct.value == ConnectionType.strDirect;
      }
      if (ct.secure.value != kInvalidValueStr) {
        isSecure = ct.secure.value == ConnectionType.strSecure;
      }
      if (ct.stream_type.value != kInvalidValueStr &&
          ct.stream_type.value.isNotEmpty) {
        streamType = ct.stream_type.value;
      }
    }
    if (isDirect == null && ffi.ffiModel.direct != null) {
      isDirect = ffi.ffiModel.direct;
    }

    final data = ffi.qualityMonitorModel.data;
    final rawDelay = data.delay?.trim();
    final delayMs = rawDelay == null ? null : int.tryParse(rawDelay);
    final rawFps = data.fps?.trim();
    final fps = (rawFps == null || rawFps.isEmpty) ? null : rawFps;
    return VioletConnectionSnapshot(
      isDirect: isDirect,
      isSecure: isSecure,
      delayMs: delayMs,
      fps: fps,
      speed: data.speed?.trim(),
      codec: data.codecFormat?.trim(),
      bitrateKb: data.targetBitrate?.trim(),
      streamType: streamType,
    );
  }
}

Color _latencyColor(int? delayMs, VioletPalette p) {
  if (delayMs == null) return p.textMuted;
  if (delayMs < 40) return p.statusOnline;
  if (delayMs <= 100) return p.statusWarning;
  return p.statusOffline;
}

Color _routeDotColor(bool? isDirect, VioletPalette p) {
  if (isDirect == true) return p.statusOnline;
  if (isDirect == false) return p.accentHover;
  return p.textMuted;
}

/// 远控画面顶部可折叠的极简连接状态浮标（直连/中继 + 延迟 + 帧率）
class VioletConnectionHud extends StatefulWidget {
  const VioletConnectionHud({
    super.key,
    required this.visible,
    this.peerId,
    this.ffi,
    this.snapshotOverride,
    this.onHide,
  });

  final bool visible;
  final String? peerId;
  final FFI? ffi;
  final VioletConnectionSnapshot? snapshotOverride;
  final VoidCallback? onHide;

  @override
  State<VioletConnectionHud> createState() => _VioletConnectionHudState();
}

class _VioletConnectionHudState extends State<VioletConnectionHud> {
  bool _expanded = false;
  double _xFraction = 0.5;

  @override
  void initState() {
    super.initState();
    widget.ffi?.qualityMonitorModel.addListener(_onModelChanged);
  }

  @override
  void didUpdateWidget(covariant VioletConnectionHud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ffi != widget.ffi) {
      oldWidget.ffi?.qualityMonitorModel.removeListener(_onModelChanged);
      widget.ffi?.qualityMonitorModel.addListener(_onModelChanged);
    }
    if (!widget.visible && _expanded) {
      _expanded = false;
    }
  }

  @override
  void dispose() {
    widget.ffi?.qualityMonitorModel.removeListener(_onModelChanged);
    super.dispose();
  }

  void _onModelChanged() {
    if (mounted) setState(() {});
  }

  VioletConnectionSnapshot _currentSnapshot() {
    if (widget.snapshotOverride != null) return widget.snapshotOverride!;
    if (widget.peerId != null && widget.ffi != null) {
      return VioletConnectionSnapshot.fromFfi(widget.peerId!, widget.ffi!);
    }
    return const VioletConnectionSnapshot();
  }

  Widget _buildPill(BuildContext context, VioletConnectionSnapshot snap) {
    final p = VioletTheme.palette(context);
    final dotColor = _routeDotColor(snap.isDirect, p);
    final delayColor = _latencyColor(snap.delayMs, p);

    return GestureDetector(
      key: const ValueKey('violet-connection-hud-pill'),
      onTap: () => setState(() => _expanded = !_expanded),
      onHorizontalDragUpdate: (details) {
        final width = MediaQuery.of(context).size.width;
        if (width <= 0) return;
        setState(() {
          _xFraction = (_xFraction + details.delta.dx / width).clamp(0.18, 0.82);
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: _expanded ? 12 : 10,
          vertical: _expanded ? 9 : 5,
        ),
        decoration: BoxDecoration(
          color: p.surface.withOpacity(0.84),
          borderRadius: BorderRadius.circular(_expanded ? 14 : 999),
          border: Border.all(
            color: _expanded
                ? p.accent.withOpacity(0.45)
                : Colors.white.withOpacity(0.14),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.28),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  snap.routeLabel,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (snap.isSecure == true) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.lock_rounded, size: 11, color: p.statusOnline),
                ],
                if (snap.delayMs != null) ...[
                  Text(
                    ' · ',
                    style: TextStyle(color: p.textMuted, fontSize: 11),
                  ),
                  Text(
                    '${snap.delayMs}ms',
                    style: TextStyle(
                      color: delayColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                if (snap.fps != null) ...[
                  Text(
                    ' · ${snap.fps}fps',
                    style: TextStyle(
                      color: p.textMuted,
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
            if (_expanded) ...[
              const SizedBox(height: 7),
              DefaultTextStyle(
                style: TextStyle(color: p.textMuted, fontSize: 11, height: 1.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (snap.codec != null && snap.codec!.isNotEmpty)
                      Text('编码器：${snap.codec}'),
                    if (snap.bitrateKb != null && snap.bitrateKb!.isNotEmpty)
                      Text('目标码率：${snap.bitrateKb} kbps'),
                    if (snap.speed != null && snap.speed!.isNotEmpty)
                      Text('实时速率：${snap.speed}'),
                    if (snap.streamType != null && snap.streamType!.isNotEmpty)
                      Text('传输层：${snap.streamType}'),
                  ],
                ),
              ),
              if (widget.onHide != null) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  key: const ValueKey('violet-connection-hud-hide'),
                  onTap: widget.onHide,
                  child: Text(
                    '隐藏状态浮标',
                    style: TextStyle(
                      color: p.accentHover,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible) return const SizedBox.shrink();

    Widget content;
    final tag =
        widget.peerId == null ? null : ConnectionTypeState.tag(widget.peerId!);
    if (widget.snapshotOverride == null &&
        tag != null &&
        Get.isRegistered<ConnectionType>(tag: tag)) {
      content = Obx(() {
        final ct = Get.find<ConnectionType>(tag: tag);
        // 显式读取响应式字段，确保直连/中继或安全态变化时实时刷新
        final _ = (ct.direct.value, ct.secure.value, ct.stream_type.value);
        return _buildPill(context, _currentSnapshot());
      });
    } else {
      content = _buildPill(context, _currentSnapshot());
    }

    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment(_xFraction * 2 - 1, -1),
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: content,
        ),
      ),
    );
  }
}

/// 嵌入控制抽屉顶部的紧凑直连/中继状态徽标
class VioletConnectionStatusPill extends StatelessWidget {
  const VioletConnectionStatusPill({
    super.key,
    required this.snapshot,
  });

  final VioletConnectionSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    final dotColor = _routeDotColor(snapshot.isDirect, p);
    final delayColor = _latencyColor(snapshot.delayMs, p);
    return Container(
      key: const ValueKey('violet-drawer-connection-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
          ),
          const SizedBox(width: 5),
          Text(
            snapshot.routeLabel,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (snapshot.delayMs != null) ...[
            Text(' · ', style: TextStyle(color: p.textMuted, fontSize: 10.5)),
            Text(
              '${snapshot.delayMs}ms',
              style: TextStyle(
                color: delayColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (snapshot.fps != null) ...[
            Text(
              ' · ${snapshot.fps}fps',
              style: TextStyle(color: p.textMuted, fontSize: 10.5),
            ),
          ],
        ],
      ),
    );
  }
}
