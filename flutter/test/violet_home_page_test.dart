import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/violet/pages/violet_home_page.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHomeDataSource extends VioletHomeDataSource {
  final List<VioletDeviceEntry> _recent = const [
    VioletDeviceEntry(id: '987654321', alias: '工作站', online: true),
    VioletDeviceEntry(id: '555666777', online: false),
  ];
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
  Future<String> loadLastRemoteId() async => '';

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
      'dashboard places LAN above remote connect, removes host/chat clutter, and handles connection',
      (tester) async {
    final ds = _FakeHomeDataSource();
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    // 同网直连卡片必须在远程连接卡片之上，且不再展示被控与聊天入口
    final lanTop =
        tester.getTopLeft(find.byKey(const ValueKey('violet-home-lan-card'))).dy;
    final connectTop = tester
        .getTopLeft(find.byKey(const ValueKey('violet-home-connect-card')))
        .dy;
    expect(lanTop, lessThan(connectTop));
    expect(find.text('本机设备 ID'), findsNothing);
    expect(find.text('被控服务'), findsNothing);
    expect(find.text('会话消息'), findsNothing);

    expect(find.text('工作站'), findsOneWidget);
    expect(find.text('555 666 777'), findsOneWidget);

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

    await tester.tap(find.text('工作站'));
    await tester.pump();
    expect(ds.lastConnectedId, '987654321');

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

    expect(find.byKey(const ValueKey('violet-nav-home')), findsOneWidget);
    expect(find.byKey(const ValueKey('violet-nav-settings')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-nav-settings')));
    await tester.pumpAndSettle();
    expect(find.text('模拟设置页'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-nav-home')));
    await tester.pumpAndSettle();
    expect(find.text('远程连接'), findsOneWidget);

    await tester.longPress(find.byKey(const ValueKey('violet-brand-title')));
    await tester.pumpAndSettle();
    expect(find.text('切换回原版 UI'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-confirm-legacy-ui')));
    await tester.pumpAndSettle();
    expect(switchedToLegacy, isTrue);
  });

  testWidgets('dashboard LAN card scans, opens direct IP, and connects LAN peers',
      (tester) async {
    final ds = _FakeHomeDataSource();
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('violet-home-lan-card')), findsOneWidget);
    expect(find.text('免账号直连'), findsOneWidget);

    final scanBtn = find.byKey(const ValueKey('violet-home-lan-scan-btn'));
    await tester.ensureVisible(scanBtn);
    await tester.pumpAndSettle();
    await tester.tap(scanBtn);
    await tester.pump();
    expect(ds.lanScanCount, 1);

    final allBtn = find.byKey(const ValueKey('violet-home-lan-all'));
    await tester.ensureVisible(allBtn);
    await tester.pumpAndSettle();
    await tester.tap(allBtn);
    await tester.pump();
    expect(ds.lanDevicesOpened, 1);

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
    expect(find.text('书房台式机'), findsOneWidget);

    final lanPeerChip = find.text('书房台式机');
    await tester.ensureVisible(lanPeerChip);
    await tester.pumpAndSettle();
    await tester.tap(lanPeerChip);
    await tester.pump();
    expect(ds.lastConnectedId, '888999000');
  });
}
