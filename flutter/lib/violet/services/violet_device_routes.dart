import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';

const String kKeyVioletDeviceRoutes = 'violet-device-routes-v1';
const int kDefaultVioletDirectPort = 21118;

typedef VioletLanTcpProbe = Future<bool> Function(
  String host,
  int port,
  Duration timeout,
);

@immutable
class VioletDeviceRouteProfile {
  const VioletDeviceRouteProfile({
    required this.peerId,
    this.alias = '',
    this.lanAddress = '',
    this.preferLanWhenReachable = true,
  });

  final String peerId;
  final String alias;
  final String lanAddress;
  final bool preferLanWhenReachable;

  bool get hasLanBinding => lanAddress.trim().isNotEmpty;
  bool get isEmpty => alias.trim().isEmpty && lanAddress.trim().isEmpty;

  VioletDeviceRouteProfile copyWith({
    String? peerId,
    String? alias,
    String? lanAddress,
    bool? preferLanWhenReachable,
  }) {
    return VioletDeviceRouteProfile(
      peerId: peerId ?? this.peerId,
      alias: alias ?? this.alias,
      lanAddress: lanAddress ?? this.lanAddress,
      preferLanWhenReachable:
          preferLanWhenReachable ?? this.preferLanWhenReachable,
    );
  }

  Map<String, dynamic> toJson() => {
        'peerId': peerId,
        'alias': alias.trim(),
        'lanAddress': lanAddress.trim(),
        'preferLanWhenReachable': preferLanWhenReachable,
      };

  static VioletDeviceRouteProfile? fromJson(Map<String, dynamic> map) {
    final rawPeerId = map['peerId'];
    if (rawPeerId is! String || rawPeerId.trim().isEmpty) return null;
    final alias = map['alias'] is String ? (map['alias'] as String).trim() : '';
    final lanAddress =
        map['lanAddress'] is String ? (map['lanAddress'] as String).trim() : '';
    final preferLan = map['preferLanWhenReachable'] is bool
        ? map['preferLanWhenReachable'] as bool
        : true;
    return VioletDeviceRouteProfile(
      peerId: VioletDeviceRouteStore.normalizeKey(rawPeerId),
      alias: alias,
      lanAddress: lanAddress,
      preferLanWhenReachable: preferLan,
    );
  }
}

@immutable
class VioletRouteResolution {
  const VioletRouteResolution({
    required this.requestedId,
    required this.target,
    required this.viaLan,
    required this.reason,
    this.profile,
  });

  final String requestedId;
  final String target;
  final bool viaLan;
  final String reason;
  final VioletDeviceRouteProfile? profile;
}

class VioletDeviceRouteStore {
  static String normalizeKey(String rawId) => trimID(rawId);

  static Map<String, VioletDeviceRouteProfile> decodeAll(String raw) {
    if (raw.trim().isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final result = <String, VioletDeviceRouteProfile>{};
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final profile = VioletDeviceRouteProfile.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
        if (profile != null && !profile.isEmpty) {
          result[profile.peerId] = profile;
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  static String encodeAll(Map<String, VioletDeviceRouteProfile> profiles) {
    final map = <String, dynamic>{};
    for (final entry in profiles.entries) {
      if (!entry.value.isEmpty) {
        map[entry.key] = entry.value.toJson();
      }
    }
    return jsonEncode(map);
  }

  static Map<String, VioletDeviceRouteProfile> loadAll() {
    try {
      final raw = bind.mainGetLocalOption(key: kKeyVioletDeviceRoutes);
      return decodeAll(raw);
    } catch (_) {
      return {};
    }
  }

  static VioletDeviceRouteProfile? find(String peerId) {
    final key = normalizeKey(peerId);
    if (key.isEmpty) return null;
    return loadAll()[key];
  }

  static Future<void> saveAll(
    Map<String, VioletDeviceRouteProfile> profiles,
  ) async {
    try {
      await bind.mainSetLocalOption(
        key: kKeyVioletDeviceRoutes,
        value: encodeAll(profiles),
      );
    } catch (error) {
      debugPrint('VioletDeviceRouteStore save failed: $error');
    }
  }

  static Future<void> upsert(VioletDeviceRouteProfile profile) async {
    final key = normalizeKey(profile.peerId);
    if (key.isEmpty) return;
    final all = loadAll();
    final cleaned = profile.copyWith(
      peerId: key,
      alias: profile.alias.trim(),
      lanAddress: profile.lanAddress.trim(),
    );
    if (cleaned.isEmpty) {
      all.remove(key);
    } else {
      all[key] = cleaned;
    }
    await saveAll(all);
  }

  static Future<void> remove(String peerId) async {
    final key = normalizeKey(peerId);
    if (key.isEmpty) return;
    final all = loadAll();
    if (all.remove(key) != null) {
      await saveAll(all);
    }
  }
}

class VioletSmartConnector {
  static bool looksLikeDirectAddress(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return false;
    return cleaned.contains('.') || cleaned.contains(':');
  }

  static (String host, int port)? parseLanHostPort(
    String raw, {
    int defaultPort = kDefaultVioletDirectPort,
  }) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final schemeIdx = trimmed.indexOf('://');
    if (schemeIdx > 0) {
      trimmed = trimmed.substring(schemeIdx + 3);
    }
    final slashIdx = trimmed.indexOf('/');
    if (slashIdx >= 0) {
      trimmed = trimmed.substring(0, slashIdx);
    }
    trimmed = trimmed.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('[')) {
      final closeIdx = trimmed.indexOf(']');
      if (closeIdx <= 1) return null;
      final host = trimmed.substring(1, closeIdx).trim();
      if (host.isEmpty) return null;
      var port = defaultPort;
      if (closeIdx + 1 < trimmed.length && trimmed[closeIdx + 1] == ':') {
        final parsed = int.tryParse(trimmed.substring(closeIdx + 2).trim());
        if (parsed == null || parsed <= 0 || parsed > 65535) return null;
        port = parsed;
      }
      return (host, port);
    }

    final firstColon = trimmed.indexOf(':');
    final lastColon = trimmed.lastIndexOf(':');
    if (firstColon > 0 && firstColon == lastColon) {
      final host = trimmed.substring(0, firstColon).trim();
      final parsed = int.tryParse(trimmed.substring(firstColon + 1).trim());
      if (host.isEmpty || parsed == null || parsed <= 0 || parsed > 65535) {
        return null;
      }
      return (host, parsed);
    }
    return (trimmed, defaultPort);
  }

  static Future<bool> defaultTcpProbe(
    String host,
    int port,
    Duration timeout,
  ) async {
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: timeout);
      return true;
    } catch (_) {
      return false;
    } finally {
      try {
        socket?.destroy();
      } catch (_) {}
    }
  }

  static Future<VioletRouteResolution> resolve({
    required String peerId,
    VioletDeviceRouteProfile? profile,
    Iterable<String> discoveredLanIds = const [],
    VioletLanTcpProbe? tcpProbe,
    Duration timeout = const Duration(milliseconds: 450),
  }) async {
    final cleaned = VioletDeviceRouteStore.normalizeKey(peerId);
    if (cleaned.isEmpty) {
      return VioletRouteResolution(
        requestedId: peerId,
        target: '',
        viaLan: false,
        reason: '连接目标为空',
        profile: profile,
      );
    }

    if (looksLikeDirectAddress(cleaned)) {
      return VioletRouteResolution(
        requestedId: cleaned,
        target: cleaned,
        viaLan: true,
        reason: '局域网直连',
        profile: profile,
      );
    }

    final probe = tcpProbe ?? defaultTcpProbe;
    if (profile != null &&
        profile.preferLanWhenReachable &&
        profile.hasLanBinding) {
      final parsed = parseLanHostPort(profile.lanAddress);
      if (parsed != null) {
        final reachable = await probe(parsed.$1, parsed.$2, timeout);
        if (reachable) {
          return VioletRouteResolution(
            requestedId: cleaned,
            target: profile.lanAddress.trim(),
            viaLan: true,
            reason: '同网直连已就绪，正在直连 ${profile.lanAddress.trim()}',
            profile: profile,
          );
        }
        return VioletRouteResolution(
          requestedId: cleaned,
          target: cleaned,
          viaLan: false,
          reason: '未在同网，已自动切换远程通道',
          profile: profile,
        );
      }
    }

    final normalizedLanIds =
        discoveredLanIds.map(VioletDeviceRouteStore.normalizeKey).toSet();
    if (normalizedLanIds.contains(cleaned)) {
      return VioletRouteResolution(
        requestedId: cleaned,
        target: cleaned,
        viaLan: true,
        reason: '已发现同网设备，优先局域网通道',
        profile: profile,
      );
    }

    return VioletRouteResolution(
      requestedId: cleaned,
      target: cleaned,
      viaLan: false,
      reason: '正在通过远程通道连接',
      profile: profile,
    );
  }
}

/// 编辑单台设备的备注名与同网直连绑定
Future<VioletDeviceRouteProfile?> showVioletDeviceRouteDialog(
  BuildContext context, {
  required String peerId,
  VioletDeviceRouteProfile? initial,
  String? suggestedAlias,
  String? suggestedLanAddress,
}) {
  return showDialog<VioletDeviceRouteProfile>(
    context: context,
    builder: (_) => _VioletDeviceRouteDialog(
      peerId: peerId,
      initial: initial,
      suggestedAlias: suggestedAlias,
      suggestedLanAddress: suggestedLanAddress,
    ),
  );
}

class _VioletDeviceRouteDialog extends StatefulWidget {
  const _VioletDeviceRouteDialog({
    required this.peerId,
    this.initial,
    this.suggestedAlias,
    this.suggestedLanAddress,
  });

  final String peerId;
  final VioletDeviceRouteProfile? initial;
  final String? suggestedAlias;
  final String? suggestedLanAddress;

  @override
  State<_VioletDeviceRouteDialog> createState() =>
      _VioletDeviceRouteDialogState();
}

class _VioletDeviceRouteDialogState extends State<_VioletDeviceRouteDialog> {
  late final TextEditingController _aliasController;
  late final TextEditingController _lanController;
  late bool _preferLan;
  String? _lanError;

  @override
  void initState() {
    super.initState();
    _aliasController = TextEditingController(
      text: widget.initial?.alias.isNotEmpty == true
          ? widget.initial!.alias
          : (widget.suggestedAlias ?? ''),
    );
    _lanController = TextEditingController(
      text: widget.initial?.lanAddress.isNotEmpty == true
          ? widget.initial!.lanAddress
          : (widget.suggestedLanAddress ?? ''),
    );
    _preferLan = widget.initial?.preferLanWhenReachable ?? true;
  }

  @override
  void dispose() {
    _aliasController.dispose();
    _lanController.dispose();
    super.dispose();
  }

  void _submit() {
    final lanText = _lanController.text.trim();
    if (lanText.isNotEmpty &&
        VioletSmartConnector.parseLanHostPort(lanText) == null) {
      setState(() => _lanError = '地址格式无效，请填如 192.168.1.50 或 192.168.1.50:21118');
      return;
    }
    Navigator.of(context).pop(
      VioletDeviceRouteProfile(
        peerId: VioletDeviceRouteStore.normalizeKey(widget.peerId),
        alias: _aliasController.text.trim(),
        lanAddress: lanText,
        preferLanWhenReachable: _preferLan,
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
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    child: Icon(Icons.alt_route_rounded,
                        color: p.accent, size: 20),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '同网直连与设备备注',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'ID: ${widget.peerId}',
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '绑定局域网 IP 后，在家会先尝试 450ms 内局域网直连，出门无法连通时自动回退远程 ID 走私有中继。',
                style: TextStyle(color: p.textMuted, fontSize: 12.2, height: 1.45),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('violet-route-alias-input'),
                controller: _aliasController,
                decoration: const InputDecoration(
                  labelText: '设备备注名（可选）',
                  hintText: '例如：宿舍主力机 / 实验室台式机',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('violet-route-lan-input'),
                controller: _lanController,
                keyboardType: TextInputType.url,
                onChanged: (_) {
                  if (_lanError != null) setState(() => _lanError = null);
                },
                decoration: InputDecoration(
                  labelText: '局域网直连地址（可选）',
                  hintText: '192.168.1.50 或 10.200.172.87:21118',
                  errorText: _lanError,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const ValueKey('violet-route-prefer-lan-switch'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '在家优先尝试局域网直连',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '关闭后将始终直接使用远程 ID 连接',
                  style: TextStyle(color: p.textMuted, fontSize: 11.5),
                ),
                value: _preferLan,
                onChanged: (v) => setState(() => _preferLan = v),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const ValueKey('violet-route-save-btn'),
                    onPressed: _submit,
                    child: const Text('保存配置'),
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
