import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediarr/scene/colors.dart';
import 'package:mediarr/scene/lead.dart';
import 'package:mediarr/scene/scene.dart';
import 'package:mediarr/screens/viewer_screen.dart';
import 'package:mediarr/timeline/layout.dart';
import 'package:mediarr_api/api.dart';

Uint8List _pixels(List<(int, int, int)> colours, int each) {
  final out = Uint8List(colours.length * each * 4);
  var i = 0;
  for (final (r, g, b) in colours) {
    for (var k = 0; k < each; k++) {
      out[i++] = r;
      out[i++] = g;
      out[i++] = b;
      out[i++] = 255;
    }
  }
  return out;
}

TimelineItem _item(int i) => TimelineItem(
  id: '$i',
  kind: TimelineItemKindEnum.photo,
  ratio: 1.5,
  isFavorite: false,
  localAt: '2026-11-04T10:00:00',
);

void main() {
  group('the accent from a photo', () {
    test('dark text reads on it and it stands out from the ground', () {
      for (final base in const [
        Color(0xFF8B0000),
        Color(0xFF102040),
        Color(0xFF2E7D32),
        Color(0xFF808080),
        Color(0xFF000000),
        Color(0xFFFFFFFF),
        Color(0xFFFFC83D),
        Color(0xFF6A1B9A),
      ]) {
        final colours = liftAccent(base);
        expect(
          contrastBetween(colours.accent, colours.deep),
          greaterThanOrEqualTo(4.5),
          reason: '$base',
        );
        expect(
          contrastBetween(colours.accent, sceneGround),
          greaterThanOrEqualTo(3),
          reason: '$base',
        );
      }
    });

    test('a photo with no colour gives the brand gold only when empty', () {
      expect(pickAccent(Uint8List(0)), brandGold.toARGB32());
      final grey = Color(pickAccent(_pixels([(120, 120, 120)], 50)));
      expect(grey.r, closeTo(grey.g, 0.01));
    });

    test('the hue that carries the most colour leads', () {
      final picked = Color(
        pickAccent(
          _pixels([
            (200, 30, 30),
            (90, 90, 90),
            (40, 60, 200),
            (200, 30, 30),
          ], 30),
        ),
      );
      expect(picked.r, greaterThan(picked.b));
      expect(picked.r, greaterThan(picked.g));
    });

    test('the backdrop is a small opaque wash', () {
      final wash = blurPixels(_pixels([(10, 200, 30)], 64 * 40), 64, 40);
      expect(wash.length, blurSide * blurSide * 4);
      expect(wash[3], 255);
    });
  });

  group('the mosaic', () {
    const width = 369.0;

    test('starts a group with a large tile beside two rows of small ones', () {
      final rows = mosaic(List.generate(10, _item), 4, width, 3);
      final block = rows.first as BlockRow;
      final side = (width - gap * 2) / 3;
      expect(block.tiles.length, blockSize(3));
      expect(block.tiles.first.width, closeTo(side * 2 + gap, 0.001));
      expect(block.height, closeTo(side * 2 + gap, 0.001));
      final indices = [
        for (final row in rows)
          ...switch (row) {
            BlockRow(:final tiles) => tiles.map((tile) => tile.index),
            TilesRow(:final tiles) => tiles.map((tile) => tile.index),
            HeaderRow() => const <int>[],
          },
      ];
      expect(indices, List.generate(10, (i) => i + 4));
    });

    test('too few photos, or two to a row, stay plain squares', () {
      expect(
        mosaic(List.generate(2, _item), 0, width, 3).whereType<BlockRow>(),
        isEmpty,
      );
      expect(
        mosaic(List.generate(9, _item), 0, width, 2).whereType<BlockRow>(),
        isEmpty,
      );
    });

    test(
      'a month tells its count, and its height is known before it loads',
      () {
        final rows = layoutMonth(
          List.generate(20, _item),
          start: 0,
          width: width,
          monthLabel: 'November 2026',
          dayLabel: formatDay,
          perRow: 3,
          withMosaic: true,
          count: 20,
        );
        expect((rows.first as HeaderRow).count, 20);
        expect(
          estimateMonthHeight(20, width, 3, true),
          greaterThan(estimateMonthHeight(20, width, 3)),
        );
      },
    );
  });

  test('a place keeps its leading photo until another is set', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(sceneLeadProvider.notifier);
    notifier.lead(SceneSlot.media, 'a');
    final first = container.read(sceneLeadProvider);
    notifier.lead(SceneSlot.media, 'a');
    expect(identical(container.read(sceneLeadProvider), first), isTrue);
    notifier.lead(SceneSlot.albums, 'b');
    notifier.lead(SceneSlot.media, null);
    expect(container.read(sceneLeadProvider), {SceneSlot.albums: 'b'});
  });

  group('frosted glass', () {
    Future<void> show(WidgetTester tester, {bool highContrast = false}) =>
        tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(highContrast: highContrast),
              child: const Scaffold(
                body: Center(
                  child: FrostedGlass(radius: 31, child: SizedBox(height: 62)),
                ),
              ),
            ),
          ),
        );

    tearDown(() => BlurBudget.disabled = false);

    testWidgets('blurs what is behind it', (tester) async {
      await show(tester);
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets('is a plain tint when more contrast is asked for', (
      tester,
    ) async {
      await show(tester, highContrast: true);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('is a plain tint when blur is too costly', (tester) async {
      BlurBudget.disabled = true;
      await show(tester);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  testWidgets('screens without a photo take the gold, others their own', (
    tester,
  ) async {
    late SceneColors outside;
    late SceneColors inside;
    final own = liftAccent(const Color(0xFF2E7D32));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            outside = SceneAccent.of(context);
            return SceneAccent(
              colors: own,
              child: Builder(
                builder: (context) {
                  inside = SceneAccent.of(context);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
      ),
    );
    expect(outside, SceneAccent.fallback);
    expect(inside, own);
  });

  testWidgets('a round glass button is 44 points and says what it does', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: GlassCircle(
              tooltip: 'Search',
              icon: const Icon(Icons.search),
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GlassCircle)), const Size(44, 44));
    await tester.tap(find.byTooltip('Search'));
    expect(taps, 1);
    expect(find.bySemanticsLabel('Search'), findsOneWidget);
  });

  testWidgets('a photo keeps its shape in its frame', (tester) async {
    await tester.pumpWidget(
      const Center(
        child: SizedBox(
          width: 300,
          height: 300,
          child: PhotoFrame(ratio: 2, radius: 30, child: SizedBox.expand()),
        ),
      ),
    );
    expect(tester.getSize(find.byType(ClipRRect)), const Size(300, 150));
  });

  testWidgets('the backdrop shows the quiet scene without a photo', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SceneBackdrop()));
    expect(find.byType(QuietBackdrop), findsOneWidget);
  });
}
