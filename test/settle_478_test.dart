import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myune_music/widgets/landscape_playback_surface.dart';

void main() {
  testWidgets(
    'right content waits, fades, blocks early input and cancels on exit',
    (tester) async {
      var visible = false;
      var reduced = false;
      late StateSetter update;
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, set) {
              update = set;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduced),
                child: SideContentEntrance(
                  visible: visible,
                  delayed: true,
                  child: TextButton(
                    onPressed: () => taps++,
                    child: const Text('content'),
                  ),
                ),
              );
            },
          ),
        ),
      );
      double opacity() => tester
          .widget<FadeTransition>(find.byType(FadeTransition).last)
          .opacity
          .value;
      update(() => visible = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(opacity(), 0);
      await tester.tap(find.text('content'), warnIfMissed: false);
      expect(taps, 0);
      await tester.pump(const Duration(milliseconds: 80));
      expect(opacity(), allOf(greaterThan(0), lessThan(1)));
      update(() => visible = false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(opacity(), 0);
      update(() {
        visible = true;
        reduced = true;
      });
      await tester.pump();
      expect(opacity(), 1);
      await tester.tap(find.text('content'));
      expect(taps, 1);
    },
  );

  testWidgets(
    'resizing during cover motion snaps once and does not restart slots',
    (tester) async {
      var mode = LandscapeCoverMode.centered;
      var size = const Size(800, 400);
      var landscape = true;
      late StateSetter update;
      final ink = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: StatefulBuilder(
              builder: (_, set) {
                update = set;
                return SizedBox.fromSize(
                  size: size,
                  child: LandscapePlaybackSurface(
                    landscape: landscape,
                    mode: mode,
                    showLyrics: false,
                    title: 'T',
                    artist: 'A',
                    onModeChanged: (_) {},
                    lyrics: const Text('Lyrics'),
                    cover: LayoutBuilder(
                      builder: (_, box) => Center(
                        child: SizedBox.square(
                          key: ink,
                          dimension: box.biggest.shortestSide * .8,
                          child: const ColoredBox(color: Colors.blue),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      final element = ink.currentContext;
      update(() => mode = LandscapeCoverMode.duet);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      update(() {
        landscape = false;
        mode = LandscapeCoverMode.standard;
      });
      await tester.pump();
      final orientationFrame = tester.getRect(find.byKey(ink));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getRect(find.byKey(ink)), orientationFrame);
      update(() => size = const Size(350, 560));
      await tester.pump();
      final rect = tester.getRect(find.byKey(ink));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getRect(find.byKey(ink)), rect);
        expect(ink.currentContext, same(element));
      }
      update(() => size = const Size(350, 540)); // later system-inset update
      await tester.pump();
      final settled = tester.getRect(find.byKey(ink));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getRect(find.byKey(ink)), settled);
      expect(ink.currentContext, same(element));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'actual cover pixels do not jump to destination size at motion start',
    (tester) async {
      var mode = LandscapeCoverMode.centered;
      late StateSetter update;
      const ink = ValueKey('square-ink');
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
                  title: 'Title',
                  artist: 'Artist',
                  onModeChanged: (value) => set(() => mode = value),
                  lyrics: const Text('Lyrics'),
                  cover: LayoutBuilder(
                    builder: (_, box) => Center(
                      child: SizedBox.square(
                        key: ink,
                        dimension: math.min(box.maxWidth, box.maxHeight) * .8,
                        child: const ColoredBox(color: Colors.blue),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      final before = tester.getRect(find.byKey(ink));
      update(() => mode = LandscapeCoverMode.duet);
      await tester.pump();
      final first = tester.getRect(find.byKey(ink));
      expect(first.width, closeTo(before.width, .01));
      expect(first.center.dx, closeTo(before.center.dx, .01));
      var previous = first;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final next = tester.getRect(find.byKey(ink));
        expect((next.center - previous.center).distance, lessThan(55));
        expect((next.width - previous.width).abs(), lessThan(20));
        previous = next;
      }
      expect(tester.takeException(), isNull);
    },
  );
}
