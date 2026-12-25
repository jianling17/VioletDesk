import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/violet/pages/violet_devices_page.dart';
import 'package:flutter_hbb/violet/services/violet_orientation_controller.dart';
import 'package:flutter_hbb/violet/services/violet_sidebar_config.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_hbb/violet/widgets/violet_remote_panels.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDevicesDataSource extends VioletDevicesDataSource {
  final Map<VioletDeviceTab, List<Peer>> _peers = {
    VioletDeviceTab.recent: [
      _peer('111222333', alias: '主力台式机', platform: 'Windows', online: true),
      _peer('444555666', alias: 'MacBook', platform: 'Mac OS', online: false),
    ],
    VioletDeviceTab.favorite: [
      _peer('111222333', alias: '主力台式机', platform: 'Windows', online: true),
    ],
    VioletDeviceTab.lan: [],
    VioletDeviceTab.addressBook: [],
  };

  final Set<String> _favs = {'111222333'};
  String? connectedPeerId;
  String? connectedAddress;
  int lanScanCount = 0;
  VioletDeviceTab? lastLoadedTab;

  static Peer _peer(
    String id, {
    String alias = '',
    String platform = 'Windows',
    bool online = false,
  }) {
    final p = Peer(
      id: id,
      hash: '',
      password: '',
      username: 'user',
      hostname: alias,
      platform: platform,
      alias: alias,
      tags: [],
      forceAlwaysRelay: false,
      rdpPort: '',
      rdpUsername: '',
      loginName: '',
      device_group_name: '',
      note: '',
    );
    p.online = online;
    return p;
  }

  @override
  List<Peer> peersFor(VioletDeviceTab tab) => _peers[tab] ?? const [];

  @override
  Set<String> get favoriteIds => _favs;

  @override
  bool get isLoggedIn => false;

  @override
  Future<void> loadTab(VioletDeviceTab tab) async {
    lastLoadedTab = tab;
    notifyListeners();
  }

  @override
  Future<void> scanLan() async {
    lanScanCount++;
    lastLoadedTab = VioletDeviceTab.lan;
    notifyListeners();
  }

  @override
  Future<void> connectAddress(BuildContext context, String rawAddress) async {
    connectedAddress = rawAddress;
  }

  @override
  Future<void> toggleFavorite(Peer peer) async {
    if (!_favs.remove(peer.id)) _favs.add(peer.id);
    notifyListeners();
  }

  @override
  Future<void> removePeer(VioletDeviceTab tab, Peer peer) async {
    _peers[tab]?.removeWhere((p) => p.id == peer.id);
    notifyListeners();
  }

  @override
  Future<void> connectPeer(
    BuildContext context,
    Peer peer, {
    bool isFileTransfer = false,
    bool isTerminal = false,
  }) async {
    connectedPeerId = peer.id;
  }
}

void main() {
  testWidgets('VioletDevicesPage filters, switches tabs, and connects peer',
      (tester) async {
    final ds = _FakeDevicesDataSource();
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletDevicesPage(dataSource: ds),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('主力台式机'), findsOneWidget);
    expect(find.text('MacBook'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('violet-devices-search')),
      'Mac',
    );
    await tester.pump();
    expect(find.text('MacBook'), findsOneWidget);
    expect(find.text('主力台式机'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('violet-devices-search')),
      '',
    );
    await tester.pump();
    await tester.tap(find.text('主力台式机'));
    expect(ds.connectedPeerId, '111222333');

    await tester.tap(find.byKey(const ValueKey('violet-devices-tab-favorite')));
    await tester.pumpAndSettle();
    expect(ds.lastLoadedTab, VioletDeviceTab.favorite);
    expect(find.text('主力台式机'), findsOneWidget);
    expect(find.text('MacBook'), findsNothing);
  });

  testWidgets(
      'VioletRemoteShortcutBar sends combos, locks modifiers, and releases on close',
      (tester) async {
    final calls = <Map<String, dynamic>>[];
    var closed = false;
    var keyboardOpened = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: Scaffold(
          body: Stack(
            children: [
              VioletRemoteShortcutBar(
                onSendKey: ({
                  required String name,
                  bool down = false,
                  bool press = true,
                  bool alt = false,
                  bool ctrl = false,
                  bool shift = false,
                  bool command = false,
                }) async {
                  calls.add({
                    'name': name,
                    'down': down,
                    'press': press,
                    'alt': alt,
                    'ctrl': ctrl,
                    'shift': shift,
                    'command': command,
                  });
                },
                onOpenSoftKeyboard: () => keyboardOpened = true,
                onClose: () => closed = true,
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('shortcut-mod-ctrl')));
    await tester.pump();
    expect(calls.last['name'], 'VK_CONTROL');
    expect(calls.last['down'], isTrue);
    expect(calls.last['press'], isFalse);

    await tester.tap(find.byKey(const ValueKey('shortcut-key-esc')));
    await tester.pump();
    expect(calls.last['name'], 'VK_ESCAPE');
    expect(calls.last['press'], isTrue);
    expect(calls.last['ctrl'], isTrue);

    await tester.tap(find.byKey(const ValueKey('shortcut-combo-alt-tab')));
    await tester.pump();
    expect(calls.last['name'], 'VK_TAB');
    expect(calls.last['alt'], isTrue);

    await tester.tap(find.byKey(const ValueKey('shortcut-bar-close')));
    await tester.pump();
    expect(closed, isTrue);
    expect(calls.last['name'], 'VK_CONTROL');
    expect(calls.last['down'], isFalse);
    expect(keyboardOpened, isFalse);
  });

  testWidgets(
      'VioletDevicesPage LAN tab guides discovery, rescans, connects direct IP, and badges LAN peers',
      (tester) async {
    final ds = _FakeDevicesDataSource();
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: VioletDevicesPage(
          dataSource: ds,
          initialTab: VioletDeviceTab.lan,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('violet-lan-status-banner')), findsOneWidget);
    expect(find.text('暂未发现同网电脑'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('violet-lan-rescan')));
    await tester.pump();
    expect(ds.lanScanCount, 1);

    await tester.tap(find.byKey(const ValueKey('violet-lan-direct-ip')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('violet-lan-direct-ip-input')),
      '192.168.1.88',
    );
    await tester.tap(find.byKey(const ValueKey('violet-lan-direct-ip-submit')));
    await tester.pumpAndSettle();
    expect(ds.connectedAddress, '192.168.1.88');

    ds._peers[VioletDeviceTab.lan] = [
      _FakeDevicesDataSource._peer('777888999', alias: '宿舍主机', online: true),
    ];
    ds.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('宿舍主机'), findsOneWidget);
    expect(find.text('局域网直连'), findsOneWidget);
  });

  test('VioletShortcutController releases all locked modifiers even on error',
      () async {
    final controller = VioletShortcutController();
    final released = <String>[];
    var failFirst = true;

    Future<void> fakeSend({
      required String name,
      bool down = false,
      bool press = true,
      bool alt = false,
      bool ctrl = false,
      bool shift = false,
      bool command = false,
    }) async {
      if (!down && !press) {
        if (failFirst) {
          failFirst = false;
          throw StateError('mock ffi failure');
        }
        released.add(name);
      }
    }

    await controller.toggleModifier('ctrl', fakeSend);
    await controller.toggleModifier('shift', fakeSend);
    expect(controller.hasLockedModifiers, isTrue);
    expect(controller.lockedLabels, ['Ctrl', 'Shift']);

    final labels = await controller.releaseAll(fakeSend);
    expect(labels, ['Ctrl', 'Shift']);
    expect(controller.hasLockedModifiers, isFalse);
    expect(released, ['VK_SHIFT']);
  });

  testWidgets(
      'VioletRemoteShortcutBar shows release-all chip and triggers haptic cues',
      (tester) async {
    final calls = <Map<String, dynamic>>[];
    var haptics = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: Scaffold(
          body: Stack(
            children: [
              VioletRemoteShortcutBar(
                onHaptic: () => haptics++,
                onSendKey: ({
                  required String name,
                  bool down = false,
                  bool press = true,
                  bool alt = false,
                  bool ctrl = false,
                  bool shift = false,
                  bool command = false,
                }) async {
                  calls.add({'name': name, 'down': down, 'press': press});
                },
                onOpenSoftKeyboard: () {},
                onClose: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('shortcut-release-all')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('shortcut-mod-ctrl')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('shortcut-mod-alt')));
    await tester.pump();
    expect(find.byKey(const ValueKey('shortcut-release-all')), findsOneWidget);
    expect(haptics, 2);

    await tester.tap(find.byKey(const ValueKey('shortcut-release-all')));
    await tester.pump();
    expect(find.byKey(const ValueKey('shortcut-release-all')), findsNothing);
    expect(haptics, 3);
    expect(
      calls.where((c) => c['down'] == false && c['press'] == false).map((c) => c['name']).toList(),
      ['VK_CONTROL', 'VK_MENU'],
    );
  });

  test('VioletOrientationController adapts phone vs tablet and cycles modes',
      () async {
    final nativeCalls = <String>[];
    final phoneCtrl = VioletOrientationController(
      useAndroidNative: true,
      shortestSideProvider: () => 390,
      invokeNativeOrientation: (mode) async => nativeCalls.add(mode),
    );
    expect(phoneCtrl.isTabletFormFactor, isFalse);
    expect(phoneCtrl.defaultRemoteMode, VioletRemoteOrientationMode.landscape);

    await phoneCtrl.applyAppDefaultOrientation();
    await phoneCtrl.applyRemoteMode(phoneCtrl.defaultRemoteMode);
    await phoneCtrl.applyRemoteMode(VioletRemoteOrientationMode.landscape.next);
    await phoneCtrl.applyRemoteMode(VioletRemoteOrientationMode.portrait.next);
    await phoneCtrl.applyRemoteMode(VioletRemoteOrientationMode.auto.next);
    expect(nativeCalls, ['default', 'landscape', 'portrait', 'auto', 'landscape']);

    final fallbackCalls = <List<DeviceOrientation>>[];
    final tabletCtrl = VioletOrientationController(
      useAndroidNative: false,
      shortestSideProvider: () => 800,
      setPreferredOrientations: (o) async => fallbackCalls.add(o),
    );
    expect(tabletCtrl.isTabletFormFactor, isTrue);
    expect(tabletCtrl.defaultRemoteMode, VioletRemoteOrientationMode.auto);

    await tabletCtrl.applyAppDefaultOrientation();
    expect(
      fallbackCalls.single,
      const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
    );
  });

  test('VioletSidebarConfig defaults, guards panel hiding, and round-trips JSON',
      () {
    final defaults = VioletSidebarConfig.defaults();
    expect(
      defaults.rightActions,
      [
        VioletSidebarActionId.close,
        VioletSidebarActionId.panel,
        VioletSidebarActionId.keyboard,
        VioletSidebarActionId.controlMode,
        VioletSidebarActionId.resetZoom,
      ],
    );
    expect(
      defaults.leftActions,
      containsAll([
        VioletSidebarActionId.shortcuts,
        VioletSidebarActionId.gestureGuide,
        VioletSidebarActionId.orientation,
        VioletSidebarActionId.more,
      ]),
    );

    // 控制面板不允许被隐藏到「无」
    final stillHasPanel = defaults.withPlacement(
      VioletSidebarActionId.panel,
      VioletSidebarPlacement.hidden,
    );
    expect(stillHasPanel.placementOf(VioletSidebarActionId.panel),
        VioletSidebarPlacement.right);

    final customized = defaults
        .withPlacement(
            VioletSidebarActionId.keyboard, VioletSidebarPlacement.left)
        .withPlacement(
            VioletSidebarActionId.gestureGuide, VioletSidebarPlacement.hidden)
        .withPositions(leftYFraction: 0.25, rightYFraction: 0.8);

    final decoded = VioletSidebarConfig.decode(customized.encode());
    expect(decoded.placementOf(VioletSidebarActionId.keyboard),
        VioletSidebarPlacement.left);
    expect(decoded.placementOf(VioletSidebarActionId.gestureGuide),
        VioletSidebarPlacement.hidden);
    expect(decoded.leftYFraction, closeTo(0.25, 0.001));
    expect(decoded.rightYFraction, closeTo(0.8, 0.001));
  });

  testWidgets('showVioletSidebarSettingsSheet stays <= half width on landscape',
      (tester) async {
    tester.view.physicalSize = const Size(900, 420);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    VioletSidebarConfig latest = VioletSidebarConfig.defaults();
    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showVioletSidebarSettingsSheet(
                  context,
                  initialConfig: latest,
                  onChanged: (next) => latest = next,
                ),
                child: const Text('打开设置'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开设置'));
    await tester.pumpAndSettle();

    final sheetWidth = tester
        .getSize(find.byKey(const ValueKey('violet-sidebar-reset-default'))
            .first)
        .width;
    expect(sheetWidth, lessThan(450));

    await tester.tap(find.byKey(const ValueKey('sidebar-cfg-close-left')));
    await tester.pump();
    expect(latest.placementOf(VioletSidebarActionId.close),
        VioletSidebarPlacement.left);
  });
}
