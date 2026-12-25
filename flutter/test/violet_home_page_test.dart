import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/violet/pages/violet_home_page.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHomeDataSource extends VioletHomeDataSource {
  final String _localId = '123456789';
  VioletServiceState _state = VioletServiceState.running;
  final List<VioletDeviceEntry> _recent = const [
    VioletDeviceEntry(id: '987654321', alias: '工作站', online: true),
    VioletDeviceEntry(id: '555666777', online: false),
  ];

  String? lastConnectedId;
  String? copiedText;
  int serverOpened = 0;
  int devicesOpened = 0;
  int chatOpened = 0;

  @override
  String get localDeviceId => _localId;

  @override
  VioletServiceState get serviceState => _state;

  @override
  String get serviceStatusLabel {
    switch (_state) {
      case VioletServiceState.running:
        return '被控已就绪';
      case VioletServiceState.connecting:
        return '连接中';
      case VioletServiceState.stopped:
        return '服务未启动';
    }
  }

  @override
  List<VioletDeviceEntry> get recentDevices => _recent;

  @override
  bool get showSettingsScanAction => false;

  @override
  bool get incomingOnly => false;

  @override
  bool get outgoingOnly => false;

  @override
  Future<void> initialize() async {}

  @override
  Future<String> loadLastRemoteId() async => '';

  @override
  Future<void> connectTo(BuildContext context, String rawId) async {
    lastConnectedId = rawId;
  }

  @override
  Future<void> copyLocalId(BuildContext context) async {
    copiedText = _localId;
    showVioletToast(context, '已复制本机 ID');
  }

  @override
  Widget buildSettingsPage() => const Center(child: Text('模拟设置页'));

  @override
  void openServerPage(BuildContext context) => serverOpened++;

  @override
  void openDevicesPage(BuildContext context) => devicesOpened++;

  @override
  void openChatPage(BuildContext context) => chatOpened++;

  void updateStatus(VioletServiceState next) {
    _state = next;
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
      expect(theme.colorScheme.primary, theme.extension<VioletPalette>()!.accent);
    }
    expect(VioletTheme.dark.brightness, Brightness.dark);
    expect(VioletTheme.light.brightness, Brightness.light);
    expect(VioletTheme.dark.scaffoldBackgroundColor, VioletPalette.dark.background);
  });

  testWidgets('dashboard renders status, recent pills, and handles connection',
      (tester) async {
    final ds = _FakeHomeDataSource();
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletHomePage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('123 456 789'), findsOneWidget);
    expect(find.text('被控已就绪'), findsOneWidget);
    expect(find.text('工作站'), findsOneWidget);
    expect(find.text('555 666 777'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-copy-id')));
    await tester.pumpAndSettle();
    expect(ds.copiedText, '123456789');
    expect(find.text('已复制本机 ID'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-service-status')));
    await tester.pump();
    expect(ds.serverOpened, 1);

    await tester.enterText(
      find.byKey(const ValueKey('violet-remote-id-input')),
      '111222333',
    );
    await tester.pump();
    expect(find.text('111 222 333'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-connect-button')));
    await tester.pump();
    expect(ds.lastConnectedId, '111222333');

    await tester.tap(find.text('工作站'));
    await tester.pump();
    expect(ds.lastConnectedId, '987654321');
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
}
