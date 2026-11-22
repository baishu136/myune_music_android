import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myune_music/page/setting/settings_provider.dart';
import 'package:myune_music/page/playlist/playlist_models.dart';
import 'package:myune_music/theme/lyric_colors.dart';
import 'package:myune_music/widgets/lyric_highlight_color_setting.dart';
import 'package:myune_music/widgets/mobile_lyrics_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'highlight defaults white and restores independently of desktop color',
    () async {
      SharedPreferences.setMockInitialValues({
        'desktopLyricsHighlightColor': 0xFF112233,
      });
      final settings = SettingsProvider();
      await settings.initializationFuture;
      expect(settings.activeLyricHighlightColor, 0xFFFFFFFF);
      await settings.setActiveLyricHighlightColor(0xFF123456);
      final restored = SettingsProvider();
      await restored.initializationFuture;
      expect(restored.activeLyricHighlightColor, 0xFF123456);
      expect(restored.desktopLyricsHighlightColor, 0xFF112233);
      settings.dispose();
      restored.dispose();
    },
  );

  testWidgets('six presets update highlight and custom picker can cancel', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.initializationFuture;
    addTearDown(settings.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: settings,
            builder: (_, _) => LyricHighlightColorSetting(settings: settings),
          ),
        ),
      ),
    );
    const names = ['红色', '蓝色', '绿色', '金色', '紫色'];
    for (var index = 0; index < names.length; index++) {
      await tester.tap(find.byTooltip(names[index]));
      await tester.pumpAndSettle();
      expect(
        settings.activeLyricHighlightColor,
        desktopLyricPresetColors[index],
      );
    }
    await tester.tap(find.byTooltip('纯白'));
    await tester.pumpAndSettle();
    expect(settings.activeLyricHighlightColor, 0xFFFFFFFF);
    await tester.tap(find.byTooltip('自定义颜色'));
    await tester.pumpAndSettle();
    expect(find.text('自定义高亮颜色'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(settings.activeLyricHighlightColor, 0xFFFFFFFF);
  });

  testWidgets('ordinary focus renders chosen highlight and updates in place', (
    tester,
  ) async {
    final color = ValueNotifier(Colors.red);
    addTearDown(color.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<Color>(
            valueListenable: color,
            builder: (_, selected, _) => MobileLyricsList(
              lines: [
                LyricLine(timestamp: Duration.zero, texts: ['Highlight']),
              ],
              active: 0,
              highlightActiveLine: true,
              highlightColor: selected,
              karaokeLyricsEnabled: false,
              isPlaying: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Color? rendered() => tester
        .widget<AnimatedDefaultTextStyle>(
          find.descendant(
            of: find.byKey(const ValueKey('mobile_lyric_0')),
            matching: find.byWidgetPredicate(
              (widget) => widget is AnimatedDefaultTextStyle,
            ),
          ),
        )
        .style
        .color;
    expect(rendered()!.toARGB32(), Colors.red.toARGB32());
    color.value = Colors.blue;
    await tester.pumpAndSettle();
    expect(rendered()!.toARGB32(), Colors.blue.toARGB32());
  });
}
