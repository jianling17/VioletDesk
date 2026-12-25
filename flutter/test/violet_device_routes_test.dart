import 'package:flutter/material.dart';
import 'package:flutter_hbb/violet/services/violet_device_routes.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseLanHostPort handles ipv4, custom port, ipv6, and invalid strings',
      () {
    expect(
      VioletSmartConnector.parseLanHostPort('192.168.1.50'),
      ('192.168.1.50', 21118),
    );
    expect(
      VioletSmartConnector.parseLanHostPort('10.200.172.87:21119'),
      ('10.200.172.87', 21119),
    );
    expect(
      VioletSmartConnector.parseLanHostPort('[fe80::1]:21118'),
      ('fe80::1', 21118),
    );
    expect(
      VioletSmartConnector.parseLanHostPort('http://192.168.1.8/path'),
      ('192.168.1.8', 21118),
    );
    expect(VioletSmartConnector.parseLanHostPort('192.168.1.8:99999'), isNull);
    expect(VioletSmartConnector.parseLanHostPort('   '), isNull);
  });

  test('VioletDeviceRouteStore round-trips profiles cleanly', () {
    final encoded = VioletDeviceRouteStore.encodeAll({
      '123456789': const VioletDeviceRouteProfile(
        peerId: '123456789',
        alias: '主力台式机',
        lanAddress: '10.200.172.87:21118',
        preferLanWhenReachable: true,
      ),
      'empty': const VioletDeviceRouteProfile(peerId: 'empty'),
    });

    final decoded = VioletDeviceRouteStore.decodeAll(encoded);
    expect(decoded.length, 1);
    expect(decoded['123456789']?.alias, '主力台式机');
    expect(decoded['123456789']?.lanAddress, '10.200.172.87:21118');
    expect(decoded['123456789']?.preferLanWhenReachable, isTrue);
  });

  test('VioletSmartConnector picks LAN when reachable and falls back to ID',
      () async {
    const profile = VioletDeviceRouteProfile(
      peerId: '987654321',
      alias: '宿舍电脑',
      lanAddress: '10.200.172.87:21118',
      preferLanWhenReachable: true,
    );

    final lanHit = await VioletSmartConnector.resolve(
      peerId: '987 654 321',
      profile: profile,
      tcpProbe: (host, port, _) async =>
          host == '10.200.172.87' && port == 21118,
    );
    expect(lanHit.viaLan, isTrue);
    expect(lanHit.target, '10.200.172.87:21118');

    final relayFallback = await VioletSmartConnector.resolve(
      peerId: '987 654 321',
      profile: profile,
      tcpProbe: (_, __, ___) async => false,
    );
    expect(relayFallback.viaLan, isFalse);
    expect(relayFallback.target, '987654321');

    final disabledLan = await VioletSmartConnector.resolve(
      peerId: '987 654 321',
      profile: profile.copyWith(preferLanWhenReachable: false),
      tcpProbe: (_, __, ___) async => true,
    );
    expect(disabledLan.viaLan, isFalse);
    expect(disabledLan.target, '987654321');
  });

  testWidgets('showVioletDeviceRouteDialog validates and returns profile',
      (tester) async {
    VioletDeviceRouteProfile? saved;

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                saved = await showVioletDeviceRouteDialog(
                  context,
                  peerId: '987 654 321',
                );
              },
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('violet-route-alias-input')),
      '实验室主机',
    );
    await tester.enterText(
      find.byKey(const ValueKey('violet-route-lan-input')),
      '192.168.1.99:70000',
    );
    await tester.tap(find.byKey(const ValueKey('violet-route-save-btn')));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(find.textContaining('地址格式无效'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('violet-route-lan-input')),
      '192.168.1.99:21118',
    );
    await tester.tap(find.byKey(const ValueKey('violet-route-save-btn')));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.peerId, '987654321');
    expect(saved!.alias, '实验室主机');
    expect(saved!.lanAddress, '192.168.1.99:21118');
    expect(saved!.preferLanWhenReachable, isTrue);
  });
}
