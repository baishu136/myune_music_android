import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myune_music/widgets/landscape_playback_surface.dart';
import 'package:myune_music/widgets/landscape_tools_panel.dart';
import 'package:myune_music/widgets/now_playing_immersive_layout.dart';
import 'package:myune_music/widgets/playback_actions_menu.dart';

void main() {
  testWidgets(
    'rotation commits chrome bounds on its first frame and retains visual',
    (tester) async {
      var split = true;
      late StateSetter update;
      final visual = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, set) {
              update = set;
              return NowPlayingImmersiveLayout(
                split: split,
                immersive: split,
                header: const Text('Header'),
                controls: const SizedBox(height: 60, child: Text('Controls')),
                visual: SizedBox.expand(key: visual),
              );
            },
          ),
        ),
      );
      final element = visual.currentContext;
      update(() => split = false);
      await tester.pump();
      final rect = tester.getRect(find.byKey(visual));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getRect(find.byKey(visual)), rect);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(visual)), rect);
      expect(visual.currentContext, same(element));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'caption moves nonlinearly with cover and duet consumes left swipe',
    (tester) async {
      var mode = LandscapeCoverMode.centered;
      late StateSetter update;
      var fullscreen = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, set) {
                update = set;
                return LandscapePlaybackSurface(
                  landscape: true,
                  mode: mode,
                  showLyrics: false,
                  title: 'Song',
                  artist: 'Artist',
                  cover: const ColoredBox(
                    key: ValueKey('cover'),
                    color: Colors.blue,
                  ),
                  lyrics: const Text('Lyrics'),
                  onFullscreenLyrics: () => fullscreen++,
                  onModeChanged: (value) => set(() => mode = value),
                );
              },
            ),
          ),
        ),
      );
      final start = tester.getTopLeft(find.text('Song'));
      update(() => mode = LandscapeCoverMode.duet);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      final quarter = tester.getTopLeft(find.text('Song'));
      await tester.pumpAndSettle();
      final end = tester.getTopLeft(find.text('Song'));
      expect((quarter - start).distance, greaterThan(0));
      expect(
        (quarter - start).distance,
        lessThan((end - start).distance * .25),
      );
      await tester.drag(
        find.byKey(const ValueKey('cover')),
        const Offset(-150, 0),
      );
      await tester.pumpAndSettle();
      expect(mode, LandscapeCoverMode.duet);
      expect(fullscreen, 0);
    },
  );

  testWidgets(
    'three dots opens panel immediately; plugins is retained independent page',
    (tester) async {
      var opens = 0;
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlaybackActionsMenu(
              onOpen: () => opens++,
              onSelected: (_) => selections++,
              compact: true,
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('播放功能'));
      await tester.pump();
      expect(opens, 1);
      expect(selections, 0);
      expect(find.byType(PopupMenuItem<PlaybackMenuAction>), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LandscapeToolsPanel(
              initial: PlaybackMenuAction.queue,
              builder: (_, page) => Text('Page ${page.name}'),
            ),
          ),
        ),
      );
      await tester.tap(
        find.byKey(const ValueKey('landscape-category-plugins')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Page plugins'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('landscape-category-queue')));
      await tester.pumpAndSettle();
      expect(find.text('Page queue'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
