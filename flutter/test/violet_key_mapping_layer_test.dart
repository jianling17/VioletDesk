import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/capsule_sidebar.dart';
import 'package:flutter_hbb/violet/theme/violet_theme.dart';
import 'package:flutter_hbb/violet/widgets/violet_key_mapping_layer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('VioletKeyMapProfile JSON export/import round-trips and rejects bad JSON',
      () {
    final defaults = VioletKeyMappingConfig.defaults();
    expect(defaults.profiles.length, 3);
    final office = defaults.activeProfile;
    final json = office.toPrettyJson();

    final parsed = VioletKeyMapProfile.tryParseJson(json);
    expect(parsed, isNotNull);
    expect(parsed!.id, office.id);
    expect(parsed.name, office.name);
    expect(parsed.keys.length, office.keys.length);
    expect(parsed.keys.first.keyName, office.keys.first.keyName);

    expect(VioletKeyMapProfile.tryParseJson('not-json'), isNull);
    expect(VioletKeyMapProfile.tryParseJson('{"id": ""}'), isNull);
  });

  testWidgets(
      'VioletKeyMappingLayer sends single/combo keys and coexists with CapsuleSidebarLayer',
      (tester) async {
    final events = <String>[];
    var sidebarTapped = 0;
    var config = VioletKeyMappingConfig.defaults();

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: Scaffold(
          body: Stack(
            children: [
              VioletKeyMappingLayer(
                visible: true,
                editMode: false,
                config: config,
                onSendKey: ({
                  required String name,
                  bool down = false,
                  bool press = true,
                  bool alt = false,
                  bool ctrl = false,
                  bool shift = false,
                  bool command = false,
                }) async {
                  events.add(
                    '$name:down=$down:press=$press:ctrl=$ctrl:cmd=$command',
                  );
                },
                onConfigChanged: (next) => config = next,
                onExitEditMode: () {},
              ),
              CapsuleSidebarLayer(
                visible: true,
                leftActions: [
                  CapsuleSidebarAction(
                    icon: Icons.keyboard,
                    label: '系统键盘',
                    caption: '键盘',
                    onPressed: () => sidebarTapped++,
                  ),
                ],
                rightActions: [
                  CapsuleSidebarAction(
                    icon: Icons.tune_rounded,
                    label: '控制面板',
                    caption: '面板',
                    onPressed: () {},
                  ),
                ],
                onDirectHandleTap: (_) => sidebarTapped++,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 单键（Esc）按下发 down，抬起发 up
    final escFinder = find.byKey(const ValueKey('violet-mapped-key-office-esc'));
    expect(escFinder, findsOneWidget);
    final escGesture = await tester.startGesture(tester.getCenter(escFinder));
    await tester.pump();
    await escGesture.up();
    await tester.pump();
    expect(events, contains('VK_ESCAPE:down=true:press=false:ctrl=false:cmd=false'));
    expect(events, contains('VK_ESCAPE:down=false:press=false:ctrl=false:cmd=false'));

    // 组合键（复制 Ctrl+C）点击发送 press + ctrl=true
    final copyFinder =
        find.byKey(const ValueKey('violet-mapped-key-office-copy'));
    await tester.tap(copyFinder);
    await tester.pump();
    expect(events, contains('VK_C:down=false:press=true:ctrl=true:cmd=false'));

    // 双侧胶囊边栏依然可正常点击（共存无冲突）
    await tester.tap(find.byKey(const ValueKey('capsule-sidebar-right-handle')));
    await tester.pump();
    expect(sidebarTapped, 1);
  });

  testWidgets(
      'VioletKeyMappingLayer edit mode supports dragging, deleting, switching presets, and adding keys',
      (tester) async {
    var config = VioletKeyMappingConfig.defaults();
    var editMode = true;

    await tester.pumpWidget(
      MaterialApp(
        theme: VioletTheme.dark,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: VioletKeyMappingLayer(
              visible: true,
              editMode: editMode,
              config: config,
              onSendKey: ({
                required String name,
                bool down = false,
                bool press = true,
                bool alt = false,
                bool ctrl = false,
                bool shift = false,
                bool command = false,
              }) async {},
              onConfigChanged: (next) => setState(() => config = next),
              onExitEditMode: () => setState(() => editMode = false),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final escKey = find.byKey(const ValueKey('violet-mapped-key-office-esc'));
    final beforeCenter = tester.getCenter(escKey);
    await tester.drag(escKey, const Offset(80, 40));
    await tester.pumpAndSettle();
    final afterCenter = tester.getCenter(escKey);
    expect(afterCenter.dx, greaterThan(beforeCenter.dx + 40));

    // 删除一个按键
    final initialCount = config.activeProfile.keys.length;
    await tester.tap(
      find.byKey(const ValueKey('violet-mapped-key-delete-office-esc')),
    );
    await tester.pumpAndSettle();
    expect(config.activeProfile.keys.length, initialCount - 1);

    // 新增一个按键
    await tester.tap(find.byKey(const ValueKey('violet-keymap-add-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('violet-keymap-create-submit')));
    await tester.pumpAndSettle();
    expect(config.activeProfile.keys.length, initialCount);

    // 切换预设
    await tester.tap(find.byKey(const ValueKey('violet-keymap-preset-btn')));
    await tester.pumpAndSettle();
    expect(config.activeProfile.id, 'terminal');

    // 完成退出编辑态
    await tester.tap(find.byKey(const ValueKey('violet-keymap-done-btn')));
    await tester.pumpAndSettle();
    expect(editMode, isFalse);
  });
}
