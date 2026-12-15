import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myune_music/widgets/android_system_bars.dart';
import 'package:myune_music/widgets/landscape_playback_surface.dart';
import 'package:myune_music/widgets/now_playing_immersive_layout.dart';
import 'package:myune_music/widgets/playback_system_ui.dart';

void _mockPlaybackUiChannel(WidgetTester tester) {
  const channel = MethodChannel('com.myune.music/playback_ui');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (_) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    ),
  );
}

void main() {
  testWidgets(
    'PlaybackSystemUi retains unkeyed Scaffold/layout state and resists >400ms delayed insets',
    (tester) async {
      _mockPlaybackUiChannel(tester);
      var size = const Size(360, 800);
      var viewPadding = const EdgeInsets.fromLTRB(4, 36, 4, 48);
      var mode = LandscapeCoverMode.standard;
      late StateSetter update;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, set) {
              update = set;
              final landscape = size.width > size.height;
              return MediaQuery(
                data: MediaQueryData(
                  size: size,
                  devicePixelRatio: 3,
                  padding: viewPadding,
                  viewPadding: viewPadding,
                ),
                child: PlaybackSystemUi(
                  child: Scaffold(
                    body: SafeArea(
                      child: NowPlayingImmersiveLayout(
                        split: landscape,
                        immersive:
                            landscape && mode != LandscapeCoverMode.standard,
                        stableLandscapeCanvas: true,
                        header: const SizedBox(
                          height: 48,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text('Header'),
                          ),
                        ),
                        controls: const SizedBox(
                          height: 120,
                          child: Text('Controls'),
                        ),
                        visual: LandscapePlaybackSurface(
                          landscape: landscape,
                          mode: landscape ? mode : LandscapeCoverMode.standard,
                          showLyrics: false,
                          title: 'Blinding Lights',
                          artist: 'The Weeknd',
                          onModeChanged: (next) => set(() => mode = next),
                          lyrics: const Text('Lyrics'),
                          cover: LayoutBuilder(
                            builder: (_, box) => Center(
                              child: SizedBox.square(
                                key: const ValueKey('probe-cover'),
                                dimension:
                                    math.min(box.maxWidth, box.maxHeight) * .8,
                                child: const ColoredBox(color: Colors.amber),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );

      final scaffoldBefore = tester.state(find.byType(Scaffold));
      final layoutBefore = tester.state(find.byType(NowPlayingImmersiveLayout));
      final surfaceBefore = tester.state(find.byType(LandscapePlaybackSurface));
      final portraitHeaderRect = tester.getRect(find.text('Header'));
      final portraitControlsRect = tester.getRect(find.text('Controls'));
      final portraitCoverRect = tester.getRect(
        find.byKey(const ValueKey('probe-cover')),
      );

      // 切至横屏并切换至双栏模式，隐藏系统栏。
      update(() {
        size = const Size(800, 360);
        viewPadding = EdgeInsets.zero;
        mode = LandscapeCoverMode.duet;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.state(find.byType(Scaffold)), same(scaffoldBefore));
      expect(
        tester.state(find.byType(LandscapePlaybackSurface)),
        same(surfaceBefore),
      );

      // 切回竖屏，但系统栏边距在首帧及 450ms 时仍未完全恢复。
      update(() {
        size = const Size(360, 800);
        viewPadding = EdgeInsets.zero;
      });
      await tester.pump();
      expect(tester.state(find.byType(Scaffold)), same(scaffoldBefore));
      expect(
        tester.state(find.byType(NowPlayingImmersiveLayout)),
        same(layoutBefore),
      );
      expect(
        tester.state(find.byType(LandscapePlaybackSurface)),
        same(surfaceBefore),
      );
      expect(tester.getRect(find.text('Header')), portraitHeaderRect);
      expect(tester.getRect(find.text('Controls')), portraitControlsRect);
      expect(
        tester.getRect(find.byKey(const ValueKey('probe-cover'))),
        portraitCoverRect,
      );

      // 200ms 时仅顶部状态栏到达，450ms（超过旧 400ms 限时）底部仍未到达，均不得回落跳变。
      update(() => viewPadding = const EdgeInsets.fromLTRB(4, 36, 4, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getRect(find.text('Header')), portraitHeaderRect);
      expect(tester.getRect(find.text('Controls')), portraitControlsRect);
      expect(
        tester.getRect(find.byKey(const ValueKey('probe-cover'))),
        portraitCoverRect,
      );

      // 550ms 时系统栏完整到达，仍与首帧及初始竖屏几何完全一致。
      await tester.pump(const Duration(milliseconds: 100));
      update(() => viewPadding = const EdgeInsets.fromLTRB(4, 36, 4, 48));
      await tester.pump();
      expect(tester.getRect(find.text('Header')), portraitHeaderRect);
      expect(tester.getRect(find.text('Controls')), portraitControlsRect);
      expect(
        tester.getRect(find.byKey(const ValueKey('probe-cover'))),
        portraitCoverRect,
      );

      // 快速再次横屏再切回竖屏（期间系统栏尚未恢复即再次横屏），缓存的竖屏边距依然有效。
      update(() {
        size = const Size(800, 360);
        viewPadding = EdgeInsets.zero;
      });
      await tester.pump();
      update(() => size = const Size(360, 800));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getRect(find.text('Header')), portraitHeaderRect);
      expect(tester.getRect(find.text('Controls')), portraitControlsRect);
      await tester.pump(const Duration(milliseconds: 800));
      update(() => viewPadding = const EdgeInsets.fromLTRB(4, 36, 4, 48));
      await tester.pump();
    },
  );

  testWidgets(
    'AndroidSystemBars protects modal sheets and pop-to-home transitions from landscape',
    (tester) async {
      _mockPlaybackUiChannel(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var size = const Size(360, 800);
      var viewPadding = const EdgeInsets.fromLTRB(0, 36, 0, 48);
      late StateSetter updateMedia;
      final navKey = GlobalKey<NavigatorState>();
      final homeSafeKey = GlobalKey();
      final modalSafeKey = GlobalKey();

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (_, set) {
            updateMedia = set;
            return MaterialApp(
              navigatorKey: navKey,
              builder: (_, child) => MediaQuery(
                data: MediaQueryData(
                  size: size,
                  devicePixelRatio: 1,
                  padding: viewPadding,
                  viewPadding: viewPadding,
                ),
                child: AndroidSystemBars(child: child!),
              ),
              home: Scaffold(
                body: SafeArea(
                  child: SizedBox.expand(
                    key: homeSafeKey,
                    child: const Text('Home'),
                  ),
                ),
              ),
            );
          },
        ),
      );

      final initialHomeRect = tester.getRect(find.byKey(homeSafeKey));
      expect(initialHomeRect, const Rect.fromLTWH(0, 36, 360, 716));
      final navState = navKey.currentState!;

      // 打开播放页。
      navState.push(
        MaterialPageRoute<void>(
          builder: (context) => PlaybackSystemUi(
            child: Scaffold(
              body: SafeArea(
                child: Column(
                  children: [
                    const Text('Player'),
                    TextButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        builder: (_) => SafeArea(
                          child: SizedBox(
                            key: modalSafeKey,
                            height: 160,
                            child: const Center(child: Text('Modal')),
                          ),
                        ),
                      ),
                      child: const Text('OpenModal'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 切至横屏并打开底部弹层，再切回竖屏（系统栏边距暂时归零）。
      tester.view.physicalSize = const Size(800, 360);
      updateMedia(() {
        size = const Size(800, 360);
        viewPadding = EdgeInsets.zero;
      });
      await tester.pump();
      await tester.tap(find.text('OpenModal'));
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(360, 800);
      updateMedia(() {
        size = const Size(360, 800);
        viewPadding = EdgeInsets.zero;
      });
      await tester.pump();
      expect(navKey.currentState, same(navState));
      final modalRectDuringRecovery = tester.getRect(find.byKey(modalSafeKey));
      expect(modalRectDuringRecovery.bottom, closeTo(800 - 48, .01));

      updateMedia(() => viewPadding = const EdgeInsets.fromLTRB(0, 36, 0, 48));
      await tester.pump();
      expect(tester.getRect(find.byKey(modalSafeKey)), modalRectDuringRecovery);

      // 关闭弹层后，再次进入横屏，并在横屏状态下直接退出播放页返回主页。
      navState.pop();
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(800, 360);
      updateMedia(() {
        size = const Size(800, 360);
        viewPadding = EdgeInsets.zero;
      });
      await tester.pump();
      navState.pop();
      await tester.pumpAndSettle();

      // 主页随后切回竖屏，在系统栏尚未恢复前应立即保持原本的安全区。
      tester.view.physicalSize = const Size(360, 800);
      updateMedia(() {
        size = const Size(360, 800);
        viewPadding = EdgeInsets.zero;
      });
      await tester.pump();
      expect(tester.getRect(find.byKey(homeSafeKey)), initialHomeRect);

      updateMedia(() => viewPadding = const EdgeInsets.fromLTRB(0, 36, 0, 48));
      await tester.pump();
      expect(tester.getRect(find.byKey(homeSafeKey)), initialHomeRect);
      await tester.pump(const Duration(seconds: 1));

      // 若在横屏期间系统导航栏实际改小（如三键切换为手势），超时兜底后应采纳新系统栏尺寸。
      final p2SafeKey = GlobalKey();
      navState.push(
        MaterialPageRoute<void>(
          builder: (_) => PlaybackSystemUi(
            child: Scaffold(
              body: SafeArea(
                child: SizedBox.expand(
                  key: p2SafeKey,
                  child: const Text('Player2'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(800, 360);
      updateMedia(() {
        size = const Size(800, 360);
        viewPadding = EdgeInsets.zero;
      });
      await tester.pump();
      tester.view.physicalSize = const Size(360, 800);
      updateMedia(() {
        size = const Size(360, 800);
        viewPadding = const EdgeInsets.fromLTRB(0, 36, 0, 24);
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.getRect(find.byKey(p2SafeKey)).bottom, 752);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.getRect(find.byKey(p2SafeKey)).bottom, 776);
    },
  );
}
