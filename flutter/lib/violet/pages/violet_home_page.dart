import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/mobile/pages/home_page.dart';
import 'package:flutter_hbb/mobile/pages/scan_page.dart';
import 'package:flutter_hbb/mobile/pages/settings_page.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:flutter_hbb/violet/pages/violet_devices_page.dart';
import 'package:flutter_hbb/violet/pages/violet_relay_diagnostics_page.dart';
import 'package:flutter_hbb/violet/pages/violet_settings_page.dart';
import 'package:flutter_hbb/violet/services/violet_device_routes.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:get/get.dart';

class VioletDeviceEntry {
  const VioletDeviceEntry({
    required this.id,
    this.alias = '',
    this.hostname = '',
    this.platform = '',
    this.online = false,
  });

  final String id;
  final String alias;
  final String hostname;
  final String platform;
  final bool online;

  String get displayLabel {
    if (alias.isNotEmpty) return alias;
    if (hostname.isNotEmpty) return hostname;
    return formatID(id);
  }
}

abstract class VioletHomeDataSource extends ChangeNotifier {
  List<VioletDeviceEntry> get recentDevices;
  List<VioletDeviceEntry> get lanDevices => const [];
  Map<String, VioletDeviceRouteProfile> get deviceRoutes => const {};
  bool get isScanningLan => false;
  bool get showSettingsScanAction;

  Future<void> initialize();
  Future<String> loadLastRemoteId();
  Future<void> scanLan() async {}
  Future<void> saveDeviceRoute(VioletDeviceRouteProfile profile) async {}
  Future<void> connectTo(BuildContext context, String rawId);
  Widget buildSettingsPage();
  void openDevicesPage(BuildContext context);
  void openLanDevicesPage(BuildContext context) => openDevicesPage(context);
  void openRelayDiagnosticsPage(BuildContext context) {}
  void openQrScanner(BuildContext context) {}
}

class FfiVioletHomeDataSource extends VioletHomeDataSource {
  final List<Timer> _lanTimers = [];
  bool _isScanningLan = false;
  bool _initialized = false;
  bool _disposed = false;
  Map<String, VioletDeviceRouteProfile> _routes = const {};

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  void _cancelLanTimers() {
    for (final timer in _lanTimers) {
      timer.cancel();
    }
    _lanTimers.clear();
  }

  @override
  Map<String, VioletDeviceRouteProfile> get deviceRoutes => _routes;

  @override
  List<VioletDeviceEntry> get recentDevices {
    final peers = gFFI.recentPeersModel.peers;
    return peers
        .take(12)
        .map(
          (Peer p) {
            final route = _routes[VioletDeviceRouteStore.normalizeKey(p.id)];
            final mergedAlias =
                (route != null && route.alias.isNotEmpty) ? route.alias : p.alias;
            return VioletDeviceEntry(
              id: p.id,
              alias: mergedAlias,
              hostname: p.hostname,
              platform: p.platform,
              online: p.online,
            );
          },
        )
        .toList(growable: false);
  }

  @override
  List<VioletDeviceEntry> get lanDevices {
    final peers = gFFI.lanPeersModel.peers;
    return peers
        .take(8)
        .map(
          (Peer p) => VioletDeviceEntry(
            id: p.id,
            alias: p.alias,
            hostname: p.hostname,
            platform: p.platform,
            online: p.online,
          ),
        )
        .toList(growable: false);
  }

  @override
  bool get isScanningLan => _isScanningLan;

  @override
  bool get showSettingsScanAction => !bind.isDisableSettings();

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    _routes = VioletDeviceRouteStore.loadAll();
    gFFI.recentPeersModel.addListener(_safeNotify);
    gFFI.lanPeersModel.addListener(_safeNotify);
    await bind.mainLoadRecentPeers();
    await bind.mainLoadLanPeers();
    unawaited(scanLan());
  }

  @override
  Future<void> saveDeviceRoute(VioletDeviceRouteProfile profile) async {
    await VioletDeviceRouteStore.upsert(profile);
    _routes = VioletDeviceRouteStore.loadAll();
    _safeNotify();
  }

  @override
  Future<void> scanLan() async {
    _cancelLanTimers();
    _isScanningLan = true;
    _safeNotify();
    try {
      bind.mainDiscover();
    } catch (error) {
      debugPrint('VioletHomePage LAN discover failed: $error');
      _isScanningLan = false;
      _safeNotify();
      return;
    }
    for (final delay in const [
      Duration(milliseconds: 600),
      Duration(milliseconds: 1800),
    ]) {
      _lanTimers.add(Timer(delay, () async {
        if (_disposed) return;
        try {
          await bind.mainLoadLanPeers();
        } catch (_) {}
        _safeNotify();
      }));
    }
    _lanTimers.add(Timer(const Duration(milliseconds: 3500), () async {
      if (_disposed) return;
      try {
        await bind.mainLoadLanPeers();
      } catch (_) {}
      _isScanningLan = false;
      _safeNotify();
    }));
  }

  @override
  Future<String> loadLastRemoteId() async {
    return await bind.mainGetLastRemoteId();
  }

  @override
  Future<void> connectTo(BuildContext context, String rawId) async {
    final cleaned = trimID(rawId);
    if (cleaned.isEmpty) {
      showVioletToast(context, '请输入远程 ID 或 IP', isError: true);
      return;
    }
    final profile = _routes[cleaned] ?? VioletDeviceRouteStore.find(cleaned);
    final resolution = await VioletSmartConnector.resolve(
      peerId: cleaned,
      profile: profile,
      discoveredLanIds: lanDevices.map((e) => e.id),
    );
    if (!context.mounted) return;
    if (profile != null && profile.hasLanBinding && profile.preferLanWhenReachable) {
      showVioletToast(
        context,
        resolution.reason,
        icon: resolution.viaLan ? Icons.lan_rounded : Icons.cloud_queue_rounded,
      );
    }
    await connect(context, resolution.target);
  }

  @override
  Widget buildSettingsPage() => const VioletSettingsPage();

  @override
  void openDevicesPage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const VioletDevicesPage()),
    );
  }

  @override
  void openLanDevicesPage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const VioletDevicesPage(initialTab: VioletDeviceTab.lan),
      ),
    );
  }

  @override
  void openRelayDiagnosticsPage(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const VioletRelayDiagnosticsPage()),
    );
  }

  @override
  void openQrScanner(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ScanPage()),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelLanTimers();
    if (_initialized) {
      gFFI.recentPeersModel.removeListener(_safeNotify);
      gFFI.lanPeersModel.removeListener(_safeNotify);
    }
    super.dispose();
  }
}

class VioletAndroidRoot extends StatefulWidget {
  const VioletAndroidRoot({super.key});

  @override
  State<VioletAndroidRoot> createState() => _VioletAndroidRootState();
}

class _VioletAndroidRootState extends State<VioletAndroidRoot> {
  bool _useLegacyUi = false;

  @override
  Widget build(BuildContext context) {
    if (_useLegacyUi) {
      return Stack(
        children: [
          HomePage(),
          Positioned(
            right: 16,
            bottom: 72,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('violet-return-from-legacy'),
                onTap: () => setState(() => _useLegacyUi = false),
                borderRadius: BorderRadius.circular(VioletTheme.pillRadius),
                child: Ink(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: VioletTheme.palette(context).accent,
                    borderRadius:
                        BorderRadius.circular(VioletTheme.pillRadius),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.white, size: 16),
                      SizedBox(width: 6),
                      Text(
                        '返回 Violet UI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return VioletHomePage(
      onSwitchToLegacyUi:
          kDebugMode ? () => setState(() => _useLegacyUi = true) : null,
    );
  }
}

class VioletHomePage extends StatefulWidget {
  const VioletHomePage({
    super.key,
    this.dataSource,
    this.onSwitchToLegacyUi,
  });

  final VioletHomeDataSource? dataSource;
  final VoidCallback? onSwitchToLegacyUi;

  @override
  State<VioletHomePage> createState() => _VioletHomePageState();
}

class _VioletHomePageState extends State<VioletHomePage> {
  late final VioletHomeDataSource _dataSource;
  late final bool _ownsDataSource;
  late final IDTextEditingController _idController;
  bool _ownsGetController = false;
  int _selectedTab = 0;
  String _lastRemoteId = '';
  bool _lanExpanded = false;
  bool _connectExpanded = false;
  bool _hasInitializedCollapseState = false;

  @override
  void initState() {
    super.initState();
    stateGlobal.isInMainPage = true;
    _ownsDataSource = widget.dataSource == null;
    _dataSource = widget.dataSource ?? FfiVioletHomeDataSource();
    _idController = IDTextEditingController();
    if (_ownsDataSource && !Get.isRegistered<IDTextEditingController>()) {
      Get.put<IDTextEditingController>(_idController);
      _ownsGetController = true;
    }
    _idController.addListener(_onIdChanged);
    _dataSource.addListener(_onDataChanged);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      await _dataSource.initialize();
      final lastId = trimID(await _dataSource.loadLastRemoteId());
      if (!mounted) return;
      _lastRemoteId = lastId;
      if (_idController.text.isEmpty && lastId.isNotEmpty) {
        _idController.id = lastId;
      }
      _syncInitialCollapseState();
      setState(() {});
    } catch (error) {
      debugPrint('VioletHomePage bootstrap failed: $error');
    }
  }

  VioletDeviceEntry? get _lastConnectedDevice {
    final recent = _dataSource.recentDevices;
    final cleanedLast = trimID(_lastRemoteId);
    if (cleanedLast.isNotEmpty) {
      for (final entry in recent) {
        if (trimID(entry.id) == cleanedLast) return entry;
      }
      return VioletDeviceEntry(id: cleanedLast);
    }
    if (recent.isNotEmpty) return recent.first;
    return null;
  }

  bool get _hasPairedDevice => _lastConnectedDevice != null;

  void _syncInitialCollapseState() {
    if (_hasInitializedCollapseState) return;
    final hasPaired = _hasPairedDevice;
    _lanExpanded = !hasPaired;
    _connectExpanded = !hasPaired;
    _hasInitializedCollapseState = true;
  }

  void _onIdChanged() {
    if (mounted) setState(() {});
  }

  void _onDataChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _idController.removeListener(_onIdChanged);
    _dataSource.removeListener(_onDataChanged);
    if (_ownsGetController && Get.isRegistered<IDTextEditingController>()) {
      Get.delete<IDTextEditingController>();
    }
    _idController.dispose();
    if (_ownsDataSource) {
      _dataSource.dispose();
    }
    super.dispose();
  }

  Future<void> _handleConnect([String? targetId]) async {
    final id = targetId ?? _idController.id;
    final cleaned = trimID(id);
    if (cleaned.isEmpty) {
      showVioletToast(context, '请输入远程 ID 或 IP', isError: true);
      return;
    }
    FocusScope.of(context).unfocus();
    _idController.id = cleaned;
    await _dataSource.connectTo(context, cleaned);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (raw.isEmpty) {
      showVioletToast(context, '剪贴板为空', isError: true);
      return;
    }
    _idController.id = raw;
    showVioletToast(context, '已粘贴远程 ID', icon: Icons.content_paste_rounded);
  }

  Future<void> _showDirectIpDialog() async {
    final target = await showDialog<String>(
      context: context,
      builder: (_) => const _VioletHomeDirectIpDialog(),
    );
    if (!mounted || target == null || target.isEmpty) return;
    await _handleConnect(target);
  }

  Future<void> _confirmSwitchToLegacy() async {
    if (widget.onSwitchToLegacyUi == null) return;
    final p = VioletTheme.palette(context);
    final confirmed = await showVioletDialog<bool>(
      context,
      icon: Icons.bug_report_rounded,
      title: '切换回原版 UI',
      content: Text(
        '将暂时切换为 RustDesk 原版界面，方便对比功能完整性。之后可点击右下角悬浮按钮随时返回 VioletDesk UI。',
        style: TextStyle(color: p.textMuted, fontSize: 13.5, height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        ElevatedButton(
          key: const ValueKey('violet-confirm-legacy-ui'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('切换原版'),
        ),
      ],
    );
    if (confirmed == true && mounted) {
      widget.onSwitchToLegacyUi?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = VioletTheme.palette(context);
    final settingsWidget = _selectedTab == 1
        ? _dataSource.buildSettingsPage()
        : const SizedBox.shrink();

    return PopScope(
      canPop: _selectedTab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedTab != 0) {
          setState(() => _selectedTab = 0);
        }
      },
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: p.background,
          titleSpacing: 20,
          centerTitle: false,
          title: GestureDetector(
            key: const ValueKey('violet-brand-title'),
            behavior: HitTestBehavior.opaque,
            onLongPress: _confirmSwitchToLegacy,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: p.accentGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.desktop_windows_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _selectedTab == 0 ? 'VioletDesk' : '设置',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (_selectedTab == 1 && _dataSource.showSettingsScanAction)
              const Padding(
                padding: EdgeInsets.only(right: 6),
                child: _SettingsScanAction(),
              ),
          ],
        ),
        body: _selectedTab == 0 ? _buildDashboard(p) : settingsWidget,
        bottomNavigationBar: _buildBottomNav(p),
      ),
    );
  }

  Widget _buildDashboard(VioletPalette p) {
    final hasInput = _idController.id.isNotEmpty;
    final lastDevice = _lastConnectedDevice;
    final hasPaired = lastDevice != null;
    final showLanExpanded = !hasPaired || _lanExpanded;
    final showConnectExpanded = !hasPaired || _connectExpanded;

    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          if (lastDevice != null) ...[
            _buildLastDeviceCard(p, lastDevice),
            const SizedBox(height: 14),
          ],
          _buildLanQuickSection(
            p,
            collapsible: hasPaired,
            expanded: showLanExpanded,
          ),
          const SizedBox(height: 14),
          _buildConnectCard(
            p,
            hasInput,
            collapsible: hasPaired,
            expanded: showConnectExpanded,
          ),
          const SizedBox(height: 16),
          _buildSecondaryEntries(p),
        ],
      ),
    );
  }

  Widget _buildCollapseToggleButton({
    required Key key,
    required VioletPalette palette,
    required bool expanded,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(VioletTheme.pillRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(VioletTheme.pillRadius),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              expanded ? '收起' : '展开',
              style: TextStyle(
                color: palette.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              expanded
                  ? Icons.keyboard_arrow_up_rounded
                  : Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editLastDeviceRoute(VioletDeviceEntry device) async {
    final key = VioletDeviceRouteStore.normalizeKey(device.id);
    final existing = _dataSource.deviceRoutes[key];
    final updated = await showVioletDeviceRouteDialog(
      context,
      peerId: formatID(device.id),
      initial: existing,
      suggestedAlias: device.alias.isNotEmpty ? device.alias : device.hostname,
    );
    if (!mounted || updated == null) return;
    await _dataSource.saveDeviceRoute(updated);
    if (mounted) {
      showVioletToast(
        context,
        updated.hasLanBinding ? '已保存同网直连绑定' : '已更新设备备注',
      );
    }
  }

  Widget _buildLastDeviceCard(VioletPalette p, VioletDeviceEntry device) {
    final formattedId = formatID(device.id);
    final route =
        _dataSource.deviceRoutes[VioletDeviceRouteStore.normalizeKey(device.id)];
    final effectiveLabel = (route != null && route.alias.isNotEmpty)
        ? route.alias
        : device.displayLabel;
    final showSubId = effectiveLabel != formattedId;
    final platformLower = device.platform.toLowerCase();
    final deviceIcon = platformLower.contains('mac')
        ? Icons.laptop_mac_rounded
        : (platformLower.contains('android')
            ? Icons.phone_android_rounded
            : (platformLower.contains('linux')
                ? Icons.terminal_rounded
                : Icons.desktop_windows_rounded));

    return Container(
      key: const ValueKey('violet-home-last-card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(VioletTheme.cardRadius + 2),
        border: Border.all(color: p.accent.withOpacity(0.45), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: p.accent.withOpacity(0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.history_rounded, size: 13, color: p.accent),
                    const SizedBox(width: 4),
                    Text(
                      '上次连接',
                      style: TextStyle(
                        color: p.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (route != null &&
                  route.hasLanBinding &&
                  route.preferLanWhenReachable) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.statusOnline.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '同网优先',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.statusOnline,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: device.online
                      ? p.statusOnline
                      : p.textMuted.withOpacity(0.45),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                device.online ? '在线' : '点此重连',
                style: TextStyle(
                  color: device.online ? p.statusOnline : p.textMuted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!VioletSmartConnector.looksLikeDirectAddress(device.id)) ...[
                const SizedBox(width: 4),
                InkWell(
                  key: const ValueKey('violet-home-last-route-edit'),
                  onTap: () => _editLastDeviceRoute(device),
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.alt_route_rounded,
                      size: 16,
                      color: route?.hasLanBinding == true
                          ? p.statusOnline
                          : p.textMuted,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: p.accentGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(deviceIcon, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      effectiveLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (showSubId || route?.hasLanBinding == true) ...[
                      const SizedBox(height: 2),
                      Text(
                        route?.hasLanBinding == true
                            ? '$formattedId · ${route!.lanAddress}'
                            : formattedId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textMuted,
                          fontSize: 12.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              gradient: p.accentGradient,
              borderRadius: BorderRadius.circular(VioletTheme.inputRadius),
              boxShadow: [
                BoxShadow(
                  color: p.accent.withOpacity(0.32),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey('violet-home-last-connect'),
                onTap: () => _handleConnect(device.id),
                borderRadius: BorderRadius.circular(VioletTheme.inputRadius),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.play_arrow_rounded,
                          size: 22, color: Colors.white),
                      SizedBox(width: 6),
                      Text(
                        '一键连接上次设备',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanQuickSection(
    VioletPalette p, {
    required bool collapsible,
    required bool expanded,
  }) {
    final lanDevices = _dataSource.lanDevices;
    final scanning = _dataSource.isScanningLan;
    final badgeText = scanning
        ? '扫描中…'
        : (lanDevices.isNotEmpty ? '发现 ${lanDevices.length} 台' : '');
    final badgeColor = lanDevices.isNotEmpty ? p.statusOnline : p.accent;

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        key: const ValueKey('violet-home-lan-card'),
        padding: EdgeInsets.fromLTRB(16, 13, 14, expanded ? 15 : 13),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(VioletTheme.cardRadius + 2),
          border: Border.all(color: p.borderSubtle),
          boxShadow: expanded
              ? [
                  BoxShadow(
                    color: badgeColor.withOpacity(0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: badgeColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: scanning
                      ? Padding(
                          padding: const EdgeInsets.all(7),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(badgeColor),
                          ),
                        )
                      : Icon(
                          Icons.wifi_tethering_rounded,
                          size: 16,
                          color: badgeColor,
                        ),
                ),
                const SizedBox(width: 10),
                Text(
                  '同网直连',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (badgeText.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                if (collapsible) ...[
                  const SizedBox(width: 6),
                  _buildCollapseToggleButton(
                    key: const ValueKey('violet-home-lan-toggle'),
                    palette: p,
                    expanded: expanded,
                    onTap: () => setState(() => _lanExpanded = !expanded),
                  ),
                ],
              ],
            ),
            if (expanded) ...[
              const SizedBox(height: 10),
              if (lanDevices.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final device in lanDevices) ...[
                        _LanQuickDeviceChip(
                          device: device,
                          palette: p,
                          onTap: () => _handleConnect(device.id),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ] else ...[
                Text(
                  scanning
                      ? '正在搜寻同一 Wi‑Fi 下的电脑…'
                      : '与电脑连在同一 Wi‑Fi 时自动发现，点开即可直连。',
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 12.2,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('violet-home-lan-scan-btn'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          side: BorderSide(color: p.borderSubtle),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed:
                            scanning ? null : () => _dataSource.scanLan(),
                        icon: const Icon(Icons.radar_rounded, size: 16),
                        label: Text(scanning ? '扫描中…' : '扫描同网'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('violet-home-lan-direct-ip'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          side: BorderSide(color: p.borderSubtle),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _showDirectIpDialog,
                        icon: const Icon(Icons.lan_rounded, size: 16),
                        label: const Text('输入 IP 直连'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    key: const ValueKey('violet-home-lan-scan'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: scanning ? null : () => _dataSource.scanLan(),
                    icon: const Icon(Icons.refresh_rounded, size: 15),
                    label: Text(scanning ? '扫描中…' : '重新扫描'),
                  ),
                  const SizedBox(width: 6),
                  TextButton.icon(
                    key: const ValueKey('violet-home-lan-all'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _dataSource.openLanDevicesPage(context),
                    icon: const Icon(Icons.devices_rounded, size: 15),
                    label: const Text('全部同网设备'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildConnectCard(
    VioletPalette p,
    bool hasInput, {
    required bool collapsible,
    required bool expanded,
  }) {
    final recent = _dataSource.recentDevices;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Container(
        key: const ValueKey('violet-home-connect-card'),
        padding: EdgeInsets.fromLTRB(16, 13, 14, expanded ? 18 : 13),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(VioletTheme.cardRadius + 2),
          border: Border.all(color: p.borderSubtle),
          boxShadow: expanded
              ? [
                  BoxShadow(
                    color: p.accent.withOpacity(0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.dialpad_rounded,
                    size: 16,
                    color: p.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '远程连接',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (collapsible) ...[
                  const SizedBox(width: 6),
                  _buildCollapseToggleButton(
                    key: const ValueKey('violet-home-connect-toggle'),
                    palette: p,
                    expanded: expanded,
                    onTap: () => setState(() => _connectExpanded = !expanded),
                  ),
                ],
              ],
            ),
            if (expanded) ...[
              const SizedBox(height: 10),
              Text(
                '跨网输入对方电脑 ID 或直连 IP 地址',
                style: TextStyle(
                  color: p.textMuted,
                  fontSize: 12.2,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('violet-remote-id-input'),
                controller: _idController,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.visiblePassword,
                textInputAction: TextInputAction.go,
                inputFormatters: [IDTextInputFormatter()],
                onSubmitted: (_) => _handleConnect(),
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  hintText: '例如 123 456 789',
                  hintStyle: TextStyle(
                    color: p.textMuted.withOpacity(0.55),
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                  filled: true,
                  fillColor: p.inputFill,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                  border: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(VioletTheme.inputRadius),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(VioletTheme.inputRadius),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(VioletTheme.inputRadius),
                    borderSide: BorderSide(
                      color: p.accent.withOpacity(0.8),
                      width: 1.5,
                    ),
                  ),
                  suffixIcon: hasInput
                      ? IconButton(
                          tooltip: '清空',
                          onPressed: () => _idController.clear(),
                          icon: Icon(Icons.close_rounded, color: p.textMuted),
                        )
                      : IconButton(
                          tooltip: '粘贴',
                          onPressed: _pasteFromClipboard,
                          icon: Icon(
                            Icons.content_paste_rounded,
                            color: p.textMuted,
                            size: 20,
                          ),
                        ),
                ),
              ),
              if (recent.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  '最近连接',
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final device in recent) ...[
                        _RecentDevicePill(
                          device: device,
                          palette: p,
                          onTap: () => _handleConnect(device.id),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  gradient: hasInput ? p.accentGradient : null,
                  color: hasInput ? null : p.surfaceElevated,
                  borderRadius: BorderRadius.circular(VioletTheme.inputRadius),
                  boxShadow: hasInput
                      ? [
                          BoxShadow(
                            color: p.accent.withOpacity(0.32),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ]
                      : null,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const ValueKey('violet-connect-button'),
                    onTap: () => _handleConnect(),
                    borderRadius:
                        BorderRadius.circular(VioletTheme.inputRadius),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 20,
                            color: hasInput ? Colors.white : p.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '发起连接',
                            style: TextStyle(
                              color: hasInput ? Colors.white : p.textMuted,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryEntries(VioletPalette p) {
    final actions = <Widget>[
      Expanded(
        child: _QuickActionCard(
          key: const ValueKey('violet-quick-devices'),
          icon: Icons.devices_rounded,
          title: '设备列表',
          subtitle: '收藏 / 发现',
          palette: p,
          onTap: () => _dataSource.openDevicesPage(context),
        ),
      ),
      Expanded(
        child: _QuickActionCard(
          key: const ValueKey('violet-quick-relay'),
          icon: Icons.monitor_heart_outlined,
          title: '中继体检',
          subtitle: '端口 / 模板',
          palette: p,
          onTap: () => _dataSource.openRelayDiagnosticsPage(context),
        ),
      ),
      Expanded(
        child: _QuickActionCard(
          key: const ValueKey('violet-quick-scan'),
          icon: Icons.qr_code_scanner_rounded,
          title: '扫码导入',
          subtitle: '中继配置码',
          palette: p,
          onTap: () => _dataSource.openQrScanner(context),
        ),
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < actions.length; i++) ...[
          actions[i],
          if (i < actions.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _buildBottomNav(VioletPalette p) {
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.borderSubtle, width: 0.8)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: _NavTabButton(
                  key: const ValueKey('violet-nav-home'),
                  icon: Icons.space_dashboard_rounded,
                  label: '主控台',
                  selected: _selectedTab == 0,
                  palette: p,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _NavTabButton(
                  key: const ValueKey('violet-nav-settings'),
                  icon: Icons.tune_rounded,
                  label: '设置',
                  selected: _selectedTab == 1,
                  palette: p,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentDevicePill extends StatelessWidget {
  const _RecentDevicePill({
    required this.device,
    required this.palette,
    required this.onTap,
  });

  final VioletDeviceEntry device;
  final VioletPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final formattedId = formatID(device.id);
    final showSubId = device.displayLabel != formattedId;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: device.online
                      ? palette.statusOnline
                      : palette.textMuted.withOpacity(0.45),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    device.displayLabel,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (showSubId)
                    Text(
                      formattedId,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 11,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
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

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VioletPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(VioletTheme.cardRadius),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.accentSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: palette.accent),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VioletPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? palette.accent : palette.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? palette.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsScanAction extends StatelessWidget {
  const _SettingsScanAction();

  @override
  Widget build(BuildContext context) {
    final actions = SettingsPage().appBarActions;
    if (actions.isEmpty) return const SizedBox.shrink();
    return actions.first;
  }
}

class _LanQuickDeviceChip extends StatelessWidget {
  const _LanQuickDeviceChip({
    required this.device,
    required this.palette,
    required this.onTap,
  });

  final VioletDeviceEntry device;
  final VioletPalette palette;
  final VoidCallback onTap;

  IconData _platformIcon(String platform) {
    final lower = platform.toLowerCase();
    if (lower.contains('mac')) return Icons.laptop_mac_rounded;
    if (lower.contains('android')) return Icons.phone_android_rounded;
    if (lower.contains('linux')) return Icons.terminal_rounded;
    return Icons.desktop_windows_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final formattedId = formatID(device.id);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.statusOnline.withOpacity(0.32)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _platformIcon(device.platform),
                size: 18,
                color: palette.statusOnline,
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        device.displayLabel,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.statusOnline,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    formattedId,
                    style: TextStyle(
                      color: palette.textMuted,
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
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

class _VioletHomeDirectIpDialog extends StatefulWidget {
  const _VioletHomeDirectIpDialog();

  @override
  State<_VioletHomeDirectIpDialog> createState() =>
      _VioletHomeDirectIpDialogState();
}

class _VioletHomeDirectIpDialogState extends State<_VioletHomeDirectIpDialog> {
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
        borderRadius: BorderRadius.circular(VioletTheme.dialogRadius),
        side: BorderSide(color: p.borderSubtle),
      ),
      title: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.lan_rounded, color: p.accent, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '局域网 IP 直连',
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
            '适合路由器开启 AP 隔离或广播受限时直接输入电脑局域网 IP（支持自定义端口）。',
            style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.45),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('violet-home-direct-ip-input'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              hintText: '例如 192.168.1.100 或 192.168.1.100:21118',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        ElevatedButton(
          key: const ValueKey('violet-home-direct-ip-submit'),
          onPressed: _submit,
          child: const Text('立即直连'),
        ),
      ],
    );
  }
}
