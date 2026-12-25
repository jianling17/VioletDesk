import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/violet/services/violet_device_routes.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';

enum VioletDeviceTab { recent, favorite, lan }

abstract class VioletDevicesDataSource extends ChangeNotifier {
  List<Peer> peersFor(VioletDeviceTab tab);
  Set<String> get favoriteIds;
  Map<String, VioletDeviceRouteProfile> get deviceRoutes => const {};
  bool get isScanningLan => false;

  Future<void> loadTab(VioletDeviceTab tab);
  Future<void> scanLan() => loadTab(VioletDeviceTab.lan);
  Future<void> toggleFavorite(Peer peer);
  Future<void> removePeer(VioletDeviceTab tab, Peer peer);
  Future<void> saveDeviceRoute(VioletDeviceRouteProfile profile) async {}
  Future<void> connectAddress(BuildContext context, String rawAddress) async {}
  Future<void> connectPeer(
    BuildContext context,
    Peer peer, {
    bool isFileTransfer = false,
    bool isTerminal = false,
  });
}

class FfiVioletDevicesDataSource extends VioletDevicesDataSource {
  bool _disposed = false;
  bool _listening = false;
  bool _isScanningLan = false;
  final List<Timer> _lanRefreshTimers = [];
  Set<String> _favIds = {};
  Map<String, VioletDeviceRouteProfile> _routes = const {};

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  void _cancelLanTimers() {
    for (final timer in _lanRefreshTimers) {
      timer.cancel();
    }
    _lanRefreshTimers.clear();
  }

  void _triggerLanDiscovery() {
    _cancelLanTimers();
    _isScanningLan = true;
    _safeNotify();
    try {
      bind.mainDiscover();
    } catch (error) {
      debugPrint('Violet LAN discover failed: $error');
      _isScanningLan = false;
      _safeNotify();
      return;
    }

    // `main_discover` runs on a background thread and listens up to ~3s.
    for (final delay in const [
      Duration(milliseconds: 600),
      Duration(milliseconds: 1800),
    ]) {
      _lanRefreshTimers.add(Timer(delay, () async {
        if (_disposed) return;
        try {
          await bind.mainLoadLanPeers();
        } catch (_) {}
        _safeNotify();
      }));
    }
    _lanRefreshTimers.add(Timer(const Duration(milliseconds: 3500), () async {
      if (_disposed) return;
      try {
        await bind.mainLoadLanPeers();
      } catch (_) {}
      _isScanningLan = false;
      _safeNotify();
    }));
  }

  void _ensureListeners() {
    if (_listening) return;
    _listening = true;
    gFFI.recentPeersModel.addListener(_safeNotify);
    gFFI.favoritePeersModel.addListener(_safeNotify);
    gFFI.lanPeersModel.addListener(_safeNotify);
  }

  @override
  List<Peer> peersFor(VioletDeviceTab tab) {
    switch (tab) {
      case VioletDeviceTab.recent:
        return gFFI.recentPeersModel.peers;
      case VioletDeviceTab.favorite:
        return gFFI.favoritePeersModel.peers;
      case VioletDeviceTab.lan:
        return gFFI.lanPeersModel.peers;
    }
  }

  @override
  Set<String> get favoriteIds => _favIds;

  @override
  Map<String, VioletDeviceRouteProfile> get deviceRoutes => _routes;

  @override
  bool get isScanningLan => _isScanningLan;

  @override
  Future<void> loadTab(VioletDeviceTab tab) async {
    _ensureListeners();
    _routes = VioletDeviceRouteStore.loadAll();
    try {
      _favIds = (await bind.mainGetFav()).toSet();
    } catch (_) {}
    switch (tab) {
      case VioletDeviceTab.recent:
        await bind.mainLoadRecentPeers();
        break;
      case VioletDeviceTab.favorite:
        await bind.mainLoadFavPeers();
        break;
      case VioletDeviceTab.lan:
        await bind.mainLoadLanPeers();
        _triggerLanDiscovery();
        break;
    }
    _safeNotify();
  }

  @override
  Future<void> scanLan() => loadTab(VioletDeviceTab.lan);

  @override
  Future<void> connectAddress(BuildContext context, String rawAddress) async {
    final cleaned = trimID(rawAddress);
    if (cleaned.isEmpty) {
      showVioletToast(context, '请输入局域网 IP 或设备 ID', isError: true);
      return;
    }
    await connect(context, cleaned);
  }

  @override
  Future<void> toggleFavorite(Peer peer) async {
    final favs = (await bind.mainGetFav()).toList();
    if (favs.contains(peer.id)) {
      favs.remove(peer.id);
    } else {
      favs.add(peer.id);
    }
    await bind.mainStoreFav(favs: favs);
    _favIds = favs.toSet();
    await bind.mainLoadFavPeers();
    _safeNotify();
  }

  @override
  Future<void> removePeer(VioletDeviceTab tab, Peer peer) async {
    switch (tab) {
      case VioletDeviceTab.recent:
        await bind.mainRemovePeer(id: peer.id);
        await bind.mainLoadRecentPeers();
        break;
      case VioletDeviceTab.favorite:
        final favs = (await bind.mainGetFav()).toList();
        if (favs.remove(peer.id)) {
          await bind.mainStoreFav(favs: favs);
          _favIds = favs.toSet();
          await bind.mainLoadFavPeers();
        }
        break;
      case VioletDeviceTab.lan:
        await bind.mainRemoveDiscovered(id: peer.id);
        await bind.mainLoadLanPeers();
        break;
    }
    _safeNotify();
  }

  @override
  Future<void> saveDeviceRoute(VioletDeviceRouteProfile profile) async {
    await VioletDeviceRouteStore.upsert(profile);
    _routes = VioletDeviceRouteStore.loadAll();
    _safeNotify();
  }

  @override
  Future<void> connectPeer(
    BuildContext context,
    Peer peer, {
    bool isFileTransfer = false,
    bool isTerminal = false,
  }) async {
    var target = peer.id;
    if (!peer.forceAlwaysRelay) {
      final route = _routes[VioletDeviceRouteStore.normalizeKey(peer.id)];
      if (route != null && route.hasLanBinding && route.preferLanWhenReachable) {
        final resolution = await VioletSmartConnector.resolve(
          peerId: peer.id,
          profile: route,
          discoveredLanIds: gFFI.lanPeersModel.peers.map((p) => p.id),
        );
        if (!context.mounted) return;
        target = resolution.target;
        showVioletToast(
          context,
          resolution.reason,
          icon: resolution.viaLan ? Icons.lan_rounded : Icons.cloud_queue_rounded,
        );
      }
    }
    await connect(
      context,
      target,
      isFileTransfer: isFileTransfer,
      isTerminal: isTerminal,
      forceRelay: peer.forceAlwaysRelay,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelLanTimers();
    if (_listening) {
      gFFI.recentPeersModel.removeListener(_safeNotify);
      gFFI.favoritePeersModel.removeListener(_safeNotify);
      gFFI.lanPeersModel.removeListener(_safeNotify);
    }
    super.dispose();
  }
}

class VioletDevicesPage extends StatefulWidget {
  const VioletDevicesPage({
    super.key,
    this.dataSource,
    this.initialTab = VioletDeviceTab.recent,
  });

  final VioletDevicesDataSource? dataSource;
  final VioletDeviceTab initialTab;

  @override
  State<VioletDevicesPage> createState() => _VioletDevicesPageState();
}

class _VioletDevicesPageState extends State<VioletDevicesPage> {
  late final VioletDevicesDataSource _ds;
  late final bool _ownsDs;
  late VioletDeviceTab _tab;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _ownsDs = widget.dataSource == null;
    _ds = widget.dataSource ?? FfiVioletDevicesDataSource();
    _tab = widget.initialTab;
    _ds.addListener(_onChanged);
    _ds.loadTab(_tab);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ds.removeListener(_onChanged);
    if (_ownsDs) _ds.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _switchTab(VioletDeviceTab next) {
    if (_tab == next) return;
    setState(() => _tab = next);
    _ds.loadTab(next);
  }

  String _tabTitle(VioletDeviceTab tab) {
    switch (tab) {
      case VioletDeviceTab.recent:
        return '最近';
      case VioletDeviceTab.favorite:
        return '收藏';
      case VioletDeviceTab.lan:
        return '局域网';
    }
  }

  IconData _platformIcon(String platform) {
    final p = platform.toLowerCase();
    if (p.contains('mac')) return Icons.laptop_mac_rounded;
    if (p.contains('android')) return Icons.phone_android_rounded;
    if (p.contains('linux')) return Icons.terminal_rounded;
    return Icons.desktop_windows_rounded;
  }

  Future<void> _showPeerActions(Peer peer) async {
    final p = VioletTheme.palette(context);
    final isFav = _ds.favoriteIds.contains(peer.id);
    final title = peer.alias.isNotEmpty
        ? peer.alias
        : (peer.hostname.isNotEmpty ? peer.hostname : formatID(peer.id));
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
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
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'ID: ${formatID(peer.id)}',
                      style: TextStyle(color: p.textMuted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: Icon(Icons.play_circle_outline_rounded, color: p.accent),
                title: Text('发起远程控制', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _ds.connectPeer(context, peer);
                },
              ),
              ListTile(
                leading: Icon(Icons.folder_copy_outlined, color: p.accent),
                title: Text('文件传输', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _ds.connectPeer(context, peer, isFileTransfer: true);
                },
              ),
              ListTile(
                leading: Icon(Icons.terminal_rounded, color: p.accent),
                title: Text('远程终端', style: TextStyle(color: p.textPrimary)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _ds.connectPeer(context, peer, isTerminal: true);
                },
              ),
              ListTile(
                leading: Icon(Icons.alt_route_rounded, color: p.accent),
                title: Text('同网直连与备注', style: TextStyle(color: p.textPrimary)),
                subtitle: Text(
                  '绑定局域网 IP，在家直连、出门自动走中继',
                  style: TextStyle(color: p.textMuted, fontSize: 11.5),
                ),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final existing = _ds.deviceRoutes[
                      VioletDeviceRouteStore.normalizeKey(peer.id)];
                  final updated = await showVioletDeviceRouteDialog(
                    context,
                    peerId: formatID(peer.id),
                    initial: existing,
                    suggestedAlias:
                        peer.alias.isNotEmpty ? peer.alias : peer.hostname,
                  );
                  if (!mounted || updated == null) return;
                  await _ds.saveDeviceRoute(updated);
                  if (mounted) {
                    showVioletToast(
                      context,
                      updated.hasLanBinding ? '已保存同网直连绑定' : '已更新设备备注',
                    );
                  }
                },
              ),
              ListTile(
                leading: Icon(
                  isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: isFav ? p.statusWarning : p.textMuted,
                ),
                title: Text(
                  isFav ? '取消收藏' : '加入收藏',
                  style: TextStyle(color: p.textPrimary),
                ),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _ds.toggleFavorite(peer);
                  if (mounted) {
                    showVioletToast(context, isFav ? '已取消收藏' : '已加入收藏');
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.copy_rounded, color: p.textMuted),
                title: Text('复制设备 ID', style: TextStyle(color: p.textPrimary)),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await Clipboard.setData(
                      ClipboardData(text: formatID(peer.id)));
                  if (mounted) {
                    showVioletToast(context, '已复制 ID：${formatID(peer.id)}');
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline_rounded,
                    color: p.statusOffline),
                title: Text('从当前列表移除',
                    style: TextStyle(color: p.statusOffline)),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _ds.removePeer(_tab, peer);
                  if (mounted) showVioletToast(context, '已移除设备记录');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDirectIpDialog() async {
    final target = await showDialog<String>(
      context: context,
      builder: (_) => const _VioletDirectIpDialog(),
    );
    if (!mounted || target == null || target.isEmpty) return;
    await _ds.connectAddress(context, target);
  }

  Widget _buildLanStatusBanner(VioletPalette p) {
    final scanning = _ds.isScanningLan;
    return Container(
      key: const ValueKey('violet-lan-status-banner'),
      margin: const EdgeInsets.fromLTRB(18, 10, 18, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.accent.withOpacity(0.24)),
      ),
      child: Row(
        children: [
          if (scanning)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(p.accent),
              ),
            )
          else
            Icon(Icons.wifi_tethering_rounded, size: 16, color: p.accent),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              scanning
                  ? '正在扫描同一 Wi‑Fi 下的设备…'
                  : '同网设备点开即可直连，不经中继服务器',
              style: TextStyle(color: p.textPrimary, fontSize: 12.2),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: scanning ? null : () => _ds.scanLan(),
            child: Text(scanning ? '扫描中' : '重扫'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(VioletPalette p) {
    final isLan = _tab == VioletDeviceTab.lan;
    final hasQuery = _query.trim().isNotEmpty;
    if (isLan && !hasQuery) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.wifi_find_rounded,
              size: 46,
              color: p.accent.withOpacity(0.7),
            ),
            const SizedBox(height: 12),
            Text(
              _ds.isScanningLan ? '正在搜索同一 Wi‑Fi 下的电脑…' : '暂未发现同网电脑',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '请确认电脑已运行 VioletDesk 且与手机连在同一 Wi‑Fi。如路由器开启 AP 隔离或防火墙拦截，可直接输入 IP 连接。',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.45),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  key: const ValueKey('violet-lan-rescan'),
                  onPressed: () => _ds.scanLan(),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('重新扫描'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('violet-lan-direct-ip'),
                  onPressed: _showDirectIpDialog,
                  icon: const Icon(Icons.lan_rounded, size: 17),
                  label: const Text('输入 IP 直连'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.devices_other_rounded,
          size: 46,
          color: p.textMuted.withOpacity(0.45),
        ),
        const SizedBox(height: 10),
        Text(
          '暂无匹配的设备记录',
          style: TextStyle(color: p.textMuted, fontSize: 13.5),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    final rawPeers = _ds.peersFor(_tab);
    final keyword = _query.trim().toLowerCase();
    final peers = keyword.isEmpty
        ? rawPeers
        : rawPeers.where((peer) {
            return peer.id.toLowerCase().contains(keyword) ||
                peer.alias.toLowerCase().contains(keyword) ||
                peer.hostname.toLowerCase().contains(keyword) ||
                peer.username.toLowerCase().contains(keyword);
          }).toList(growable: false);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: const Text('设备列表'),
        actions: [
          IconButton(
            tooltip: _tab == VioletDeviceTab.lan ? '重新扫描局域网' : '刷新列表',
            onPressed: () =>
                _tab == VioletDeviceTab.lan ? _ds.scanLan() : _ds.loadTab(_tab),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
              child: TextField(
                key: const ValueKey('violet-devices-search'),
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                style: TextStyle(color: p.textPrimary, fontSize: 14.5),
                decoration: InputDecoration(
                  hintText: '搜索设备名称、备注或 ID',
                  prefixIcon: Icon(Icons.search_rounded, color: p.textMuted),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: Icon(Icons.close_rounded, color: p.textMuted),
                        )
                      : null,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Row(
                  children: [
                    for (final tab in VioletDeviceTab.values)
                      Expanded(
                        child: InkWell(
                          key: ValueKey('violet-devices-tab-${tab.name}'),
                          onTap: () => _switchTab(tab),
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: _tab == tab ? p.accentGradient : null,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _tabTitle(tab),
                              style: TextStyle(
                                color:
                                    _tab == tab ? Colors.white : p.textMuted,
                                fontSize: 13,
                                fontWeight: _tab == tab
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_tab == VioletDeviceTab.lan) _buildLanStatusBanner(p),
            const SizedBox(height: 12),
            Expanded(
              child: peers.isEmpty
                  ? Center(child: _buildEmptyState(p))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                      itemCount: peers.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final peer = peers[index];
                        final route = _ds.deviceRoutes[
                            VioletDeviceRouteStore.normalizeKey(peer.id)];
                        final title = (route != null && route.alias.isNotEmpty)
                            ? route.alias
                            : (peer.alias.isNotEmpty
                                ? peer.alias
                                : (peer.hostname.isNotEmpty
                                    ? peer.hostname
                                    : formatID(peer.id)));
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _ds.connectPeer(context, peer),
                            onLongPress: () => _showPeerActions(peer),
                            borderRadius:
                                BorderRadius.circular(VioletTheme.cardRadius),
                            child: Ink(
                              padding:
                                  const EdgeInsets.fromLTRB(14, 13, 8, 13),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(
                                    VioletTheme.cardRadius),
                                border: Border.all(color: p.borderSubtle),
                              ),
                              child: Row(
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        width: 42,
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: p.accentSoft,
                                          borderRadius:
                                              BorderRadius.circular(13),
                                        ),
                                        child: Icon(
                                          _platformIcon(peer.platform),
                                          color: p.accent,
                                          size: 21,
                                        ),
                                      ),
                                      Positioned(
                                        right: -2,
                                        bottom: -2,
                                        child: Container(
                                          width: 11,
                                          height: 11,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: peer.online
                                                ? p.statusOnline
                                                : p.textMuted.withOpacity(0.5),
                                            border: Border.all(
                                              color: p.surface,
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.textPrimary,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                '${formatID(peer.id)}${peer.username.isNotEmpty ? " · ${peer.username}" : ""}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: p.textMuted,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            if (_tab == VioletDeviceTab.lan ||
                                                (route != null &&
                                                    route.hasLanBinding &&
                                                    route
                                                        .preferLanWhenReachable)) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 1.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: p.statusOnline
                                                      .withOpacity(0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  _tab == VioletDeviceTab.lan
                                                      ? '局域网直连'
                                                      : '同网优先',
                                                  style: TextStyle(
                                                    color: p.statusOnline,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: '更多操作',
                                    onPressed: () => _showPeerActions(peer),
                                    icon: Icon(
                                      Icons.more_vert_rounded,
                                      color: p.textMuted,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VioletDirectIpDialog extends StatefulWidget {
  const _VioletDirectIpDialog();

  @override
  State<_VioletDirectIpDialog> createState() => _VioletDirectIpDialogState();
}

class _VioletDirectIpDialogState extends State<_VioletDirectIpDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    return AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: p.borderSubtle),
      ),
      title: Row(
        children: [
          Icon(Icons.lan_rounded, color: p.accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '输入 IP 局域网直连',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '当路由器开启 AP 隔离或广播被拦截时，可直接输入电脑的局域网 IP（如 192.168.1.23）。电脑端需开启“直接 IP 访问”。',
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.45),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('violet-lan-direct-ip-input'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            style: TextStyle(color: p.textPrimary, fontSize: 14.5),
            decoration: const InputDecoration(
              hintText: '例如：192.168.1.23',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        ElevatedButton(
          key: const ValueKey('violet-lan-direct-ip-submit'),
          onPressed: _submit,
          child: const Text('连接'),
        ),
      ],
    );
  }
}
