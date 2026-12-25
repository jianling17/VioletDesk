import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/violet/pages/violet_home_page.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHomeDataSource extends VioletHomeDataSource {
  _FakeHomeDataSource({
    List<VioletDeviceEntry>? recent,
    this.lastId = '',
  }) : _recent = recent ??
            const [
              VioletDeviceEntry(id: '987654321', alias: '工作站', online: true),
              VioletDeviceEntry(id: '555666777', online: false),
            ];

  final List<VioletDeviceEntry> _recent;
  final String lastId;
  List<VioletDeviceEntry> _lan = const [];

  String? lastConnectedId;
  int devicesOpened = 0;
  int lanDevicesOpened = 0;
  int lanScanCount = 0;
  int relayOpened = 0;
  int qrOpened = 0;

  @override
  List<VioletDeviceEntry> get recentDevices => _recent;

  @override
  List<VioletDeviceEntry> get lanDevices => _lan;

  @override
  bool get showSettingsScanAction => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> loadLastRemoteId() async => lastId;

  @override
  Future<void> scanLan() async {
    lanScanCount++;
    notifyListeners();
  }

  @override
  Future<void> connectTo(BuildContext context, String rawId) async {
    lastConnectedId = rawId;
  }

  @override
  Widget buildSettingsPage() => const Center(child: Text('模拟设置页'));

  @override
  void openDevicesPage(BuildContext context) => devicesOpened++;

  @override
  void openLanDevicesPage(BuildContext context) => lanDevicesOpened++;

  @override
  void openRelayDiagnosticsPage(BuildContext context) => relayOpened++;

  @override
  void openQrScanner(BuildContext context) => qrOpened++;

  void updateLanDevices(List<VioletDeviceEntry> next) {
    _lan = next;
    notifyListeners();
  }
}

void main() {
  test('VioletTheme provides required upstream extensions in light and dark',
      () {
    for (final theme in [VioletTheme.light, VioletTheme.dark]) {
      expect(theme.extension<VioletPalette>(), isNotNull);
      expect(theme.extension<ColorThemeExtension>(), isNotNull);
      expect(theme.extension<TabbarTheme>(), isNotNull);
      expect(
          theme.colorScheme.primary, theme.extension<VioletPalette>()!.accent);
    }
    expect(VioletTheme.dark.brightness, Brightness.dark);
    expect(VioletTheme.light.brightness, Brightness.light);
    expect(
        VioletTheme.dark.scaffoldBackgroundColor, VioletPalette.dark.background);
  });

  testWidgets(
      'paired home shows last device card on top with collapsible LAN and remote cards',
      (tester) async {
    final ds = _FakeHomeDataSource(lastId: '987654321');
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    final lastTop =
        tester.getTopLeft(find.byKey(const ValueKey('violet-home-last-card'))).dy;
    final lanTop =
        tester.getTopLeft(find.byKey(const ValueKey('violet-home-lan-card'))).dy;
    final connectTop = tester
        .getTopLeft(find.byKey(const ValueKey('violet-home-connect-card')))
        .dy;
    expect(lastTop, lessThan(lanTop));
    expect(lanTop, lessThan(connectTop));

    // 默认收起同网直连与远程连接，但保留展开按钮
    expect(find.byKey(const ValueKey('violet-home-lan-toggle')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('violet-home-connect-toggle')), findsOneWidget);
    expect(find.byKey(const ValueKey('violet-remote-id-input')), findsNothing);
    expect(find.text('本机设备 ID'), findsNothing);
    expect(find.text('被控服务'), findsNothing);
    expect(find.text('会话消息'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('violet-home-last-connect')));
    await tester.pump();
    expect(ds.lastConnectedId, '987654321');

    // 展开远程连接并输入新 ID
    await tester.tap(find.byKey(const ValueKey('violet-home-connect-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('violet-remote-id-input')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('violet-remote-id-input')),
      '111222333',
    );
    await tester.pump();
    expect(find.text('111 222 333'), findsOneWidget);

    final connectBtn = find.byKey(const ValueKey('violet-connect-button'));
    await tester.ensureVisible(connectBtn);
    await tester.pumpAndSettle();
    await tester.tap(connectBtn);
    await tester.pump();
    expect(ds.lastConnectedId, '111222333');

    // 再次收起远程连接
    await tester.ensureVisible(
      find.byKey(const ValueKey('violet-home-connect-toggle')),
    );
    await tester.tap(find.byKey(const ValueKey('violet-home-connect-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('violet-remote-id-input')), findsNothing);

    // 快捷卡片入口
    final relayQuick = find.byKey(const ValueKey('violet-quick-relay'));
    await tester.ensureVisible(relayQuick);
    await tester.pumpAndSettle();
    await tester.tap(relayQuick);
    expect(ds.relayOpened, 1);

    final scanQuick = find.byKey(const ValueKey('violet-quick-scan'));
    await tester.ensureVisible(scanQuick);
    await tester.pumpAndSettle();
    await tester.tap(scanQuick);
    expect(ds.qrOpened, 1);
  });

  testWidgets(
      'unpaired home hides last device card and expands LAN above remote without collapse toggles',
      (tester) async {
    final ds = _FakeHomeDataSource(recent: const [], lastId: '');
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('violet-home-last-card')), findsNothing);
    expect(find.byKey(const ValueKey('violet-home-lan-toggle')), findsNothing);
    expect(
        find.byKey(const ValueKey('violet-home-connect-toggle')), findsNothing);

    final lanTop =
        tester.getTopLeft(find.byKey(const ValueKey('violet-home-lan-card'))).dy;
    final connectTop = tester
        .getTopLeft(find.byKey(const ValueKey('violet-home-connect-card')))
        .dy;
    expect(lanTop, lessThan(connectTop));
    expect(find.text('免账号直连'), findsNothing);

    final scanBtn = find.byKey(const ValueKey('violet-home-lan-scan-btn'));
    await tester.ensureVisible(scanBtn);
    await tester.pumpAndSettle();
    await tester.tap(scanBtn);
    await tester.pump();
    expect(ds.lanScanCount, 1);

    final directIpBtn = find.byKey(const ValueKey('violet-home-lan-direct-ip'));
    await tester.ensureVisible(directIpBtn);
    await tester.pumpAndSettle();
    await tester.tap(directIpBtn);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('violet-home-direct-ip-input')),
      '192.168.1.99',
    );
    await tester.tap(find.byKey(const ValueKey('violet-home-direct-ip-submit')));
    await tester.pumpAndSettle();
    expect(ds.lastConnectedId, '192.168.1.99');

    ds.updateLanDevices(const [
      VioletDeviceEntry(
        id: '888999000',
        alias: '书房台式机',
        platform: 'Windows',
        online: true,
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('发现 1 台'), findsOneWidget);

    final lanPeerChip = find.text('书房台式机');
    await tester.ensureVisible(lanPeerChip);
    await tester.pumpAndSettle();
    await tester.tap(lanPeerChip);
    await tester.pump();
    expect(ds.lastConnectedId, '888999000');
  });

  testWidgets('dual-tab nav and hidden long-press legacy switch work',
      (tester) async {
    final ds = _FakeHomeDataSource();
    var switchedToLegacy = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(
          dataSource: ds,
          onSwitchToLegacyUi: () => switchedToLegacy = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('violet-nav-settings')));
    await tester.pumpAndSettle();
    expect(find.text('模拟设置页'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-nav-home')));
    await tester.pumpAndSettle();
    expect(find.text('上次连接'), findsOneWidget);

    await tester.longPress(find.byKey(const ValueKey('violet-brand-title')));
    await tester.pumpAndSettle();
    expect(find.text('切换回原版 UI'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-confirm-legacy-ui')));
    await tester.pumpAndSettle();
    expect(switchedToLegacy, isTrue);
  });

  testWidgets('expanding LAN card on 360dp narrow phone does not overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final ds = _FakeHomeDataSource(lastId: '987654321');
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('violet-home-lan-toggle')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('violet-home-lan-scan')), findsOneWidget);
    expect(find.byKey(const ValueKey('violet-home-lan-all')), findsOneWidget);
  });

  testWidgets(
      'remote connect toggle stays at exact same position when expanded and aligns with LAN toggle',
      (tester) async {
    final ds = _FakeHomeDataSource(lastId: '987654321');
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    final lanToggle = find.byKey(const ValueKey('violet-home-lan-toggle'));
    final connectToggle =
        find.byKey(const ValueKey('violet-home-connect-toggle'));
    final lanRight = tester.getTopRight(lanToggle).dx;
    final collapsedPos = tester.getTopRight(connectToggle);
    expect(collapsedPos.dx, closeTo(lanRight, 0.5));

    await tester.tap(connectToggle);
    await tester.pumpAndSettle();
    final expandedPos = tester.getTopRight(connectToggle);
    expect(expandedPos.dx, closeTo(collapsedPos.dx, 0.5));
    expect(expandedPos.dy, closeTo(collapsedPos.dy, 0.5));
  });
}
