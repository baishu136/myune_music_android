import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myune_music/widgets/playback_system_ui.dart';

void main() {
  testWidgets(
    'portrait reserves its system bars before their visibility animation completes',
    (tester) async {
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
      var size = const Size(400, 800);
      var padding = const EdgeInsets.only(top: 24, bottom: 48);
      var keyboard = 0.0;
      late StateSetter update;
      final content = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, set) {
              update = set;
              return MediaQuery(
                data: MediaQueryData(
                  size: size,
                  padding: padding,
                  viewPadding: padding,
                  viewInsets: EdgeInsets.only(bottom: keyboard),
                ),
                child: PlaybackSystemUi(
                  child: SafeArea(child: SizedBox.expand(key: content)),
                ),
              );
            },
          ),
        ),
      );
      final before = tester.getRect(find.byKey(content));
      final element = content.currentContext;
      update(() {
        size = const Size(800, 400);
        padding = EdgeInsets.zero;
      });
      await tester.pump();
      update(() => size = const Size(400, 800));
      await tester.pump();
      expect(tester.getRect(find.byKey(content)), before);
      update(() => padding = const EdgeInsets.only(top: 12, bottom: 24));
      await tester.pump();
      expect(tester.getRect(find.byKey(content)), before);
      update(() => padding = const EdgeInsets.only(top: 24, bottom: 48));
      await tester.pump();
      expect(tester.getRect(find.byKey(content)), before);
      expect(content.currentContext, same(element));
      update(() {
        keyboard = 300;
        padding = const EdgeInsets.only(top: 24);
      });
      await tester.pump();
      expect(MediaQuery.paddingOf(content.currentContext!).bottom, 0);
      expect(tester.getRect(find.byKey(content)).bottom, 600);
    },
  );
}
