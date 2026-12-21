import 'dart:async' show Completer, unawaited;
import 'dart:convert' show utf8;
import 'dart:io' show File;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderImage;
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/reduce_motion_scope.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_doc_view.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_screen.dart';

import '../../support/l10n_harness.dart';
import '../../support/pump_until.dart';

/// A heading opened from Find or a link stays the reading point while the
/// screenshots above it load (#3156). Screenshots take no space until they
/// have decoded, so a heading scrolled to on the first layout is pushed down
/// by every screenshot above it that loads afterwards.
///
/// The screenshots' bytes come from [_GatedBundle], which holds them back
/// until the test releases them, and the test then awaits the decode itself:
/// nothing here waits on a timer or a fixed delay. The guides are fixtures,
/// so positions do not move when the real guides are edited.

const String _image = 'images/collection-search-filters.png';
const String _imageKey = 'assets/docs/user/$_image';

/// Four screenshots above the target heading, then enough text that the
/// heading can sit at the top of the view at every window size tested.
String _targetGuide() {
  final b = StringBuffer('# Collection\n\n## Overview\n\n');
  for (var i = 0; i < 4; i++) {
    b.writeln('![Screenshot $i of the collection]($_image)\n');
    b.writeln('Overview paragraph $i.\n');
  }
  b.writeln('## Add a dance\n\nThe dance section.\n');
  for (var i = 0; i < 80; i++) {
    b.writeln('Later paragraph $i.\n');
  }
  return b.toString();
}

final Map<String, String> _docs = {
  'README.md': '# Hub\n\n[Start](start.md)\n',
  'start.md':
      '# Start\n\n## Begin\n\n[To the dance](collection.md#add-a-dance)\n',
  'collection.md': _targetGuide(),
};

/// The guides, and the one bundled screenshot they use, whose bytes are held
/// back until [release].
class _GatedBundle extends CachingAssetBundle {
  _GatedBundle(this.imageBytes);

  final ByteData imageBytes;
  final Completer<void> _gate = Completer<void>();

  static const _dir = 'assets/docs/user/';

  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      final manifest = <String, Object>{
        for (final id in _docs.keys)
          '$_dir$id': [
            {'asset': '$_dir$id'},
          ],
        _imageKey: [
          {'asset': _imageKey},
        ],
      };
      return const StandardMessageCodec().encodeMessage(manifest)!;
    }
    if (key == _imageKey) {
      await _gate.future;
      return imageBytes;
    }
    final doc = _docs[key.replaceFirst(_dir, '')];
    if (doc == null) throw FlutterError('No fixture for $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(doc)));
  }
}

/// The screenshot's real bytes, read once from the app's assets.
final ByteData _bytes = ByteData.sublistView(File(_imageKey).readAsBytesSync());

final Finder _view = find.byType(UserGuideDocView);
final Finder _heading = find.descendant(
  of: _view,
  matching: find.text('Add a dance'),
);

String _title(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('user-guide-title'))).data!;

ScrollController _scroll(WidgetTester tester) => tester
    .widget<SingleChildScrollView>(
      find.descendant(of: _view, matching: find.byType(SingleChildScrollView)),
    )
    .controller!;

Finder get _images => find.descendant(of: _view, matching: find.byType(Image));

/// Whether every screenshot in the open guide has a decoded frame.
bool _imagesDrawn(WidgetTester tester) {
  final images = tester.renderObjectList<RenderImage>(
    find.descendant(of: _view, matching: find.byType(RawImage)),
  );
  return images.length == 4 && images.every((i) => i.image != null);
}

/// Releases the screenshots' bytes and waits for their decode itself, by
/// resolving the same providers the guide's images use, then lets the guide
/// lay them out.
Future<void> _loadImages(WidgetTester tester, _GatedBundle bundle) async {
  bundle.release();
  final element = tester.element(_images.first);
  final providers = tester
      .widgetList<Image>(_images)
      .map((image) => image.image)
      .toList();
  expect(providers, hasLength(4));
  await tester.runAsync(
    () => Future.wait([
      for (final provider in providers) precacheImage(provider, element),
    ]),
  );
  await tester.pumpAndSettle();
  expect(_imagesDrawn(tester), isTrue, reason: 'the screenshots decoded');
}

/// The heading's top relative to the top of the view.
double _headingTop(WidgetTester tester) =>
    tester.getRect(_heading).top - tester.getRect(_view).top;

/// Where a heading opened by anchor sits: its top at the top of the view.
const double _anchoredTop = 0;

Future<_GatedBundle> _pumpGuide(
  WidgetTester tester, {
  required Size size,
  double textScale = 1,
  bool? reduceMotion,
  Locale? locale,
}) async {
  final bundle = _GatedBundle(_bytes);
  await _pumpApp(
    tester,
    bundle,
    size: size,
    textScale: textScale,
    reduceMotion: reduceMotion,
    locale: locale,
  );
  await pumpUntilFound(tester, find.byType(Markdown));
  await tester.pumpAndSettle();
  return bundle;
}

/// Pumps the app around the guide; pumped again with the same [bundle], it
/// keeps the guide's state, as resizing a window does.
Future<void> _pumpApp(
  WidgetTester tester,
  _GatedBundle bundle, {
  required Size size,
  double textScale = 1,
  bool? reduceMotion,
  Locale? locale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: ReduceMotionScope(
          notifier: ValueNotifier<bool?>(reduceMotion),
          child: DefaultAssetBundle(
            bundle: bundle,
            child: Scaffold(
              body: UserGuideScreen(bundle: bundle, initialDoc: 'start.md'),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Opens the dance heading by the start guide's link.
Future<void> _openByLink(WidgetTester tester) async {
  _followLink(tester);
  await _openedCollection(tester);
}

void _followLink(WidgetTester tester) {
  tester.widget<Markdown>(find.byType(Markdown)).onTapLink!(
    'link',
    'collection.md#add-a-dance',
    '',
  );
}

/// Follows the link and stops while the scroll to the heading is animating,
/// frame by frame on the test clock.
Future<void> _openByLinkMidAnimation(WidgetTester tester) async {
  _followLink(tester);
  await pumpUntil(
    tester,
    () => _title(tester) == 'Collection',
    description: 'the collection guide',
  );
  await pumpUntil(
    tester,
    () => find.text('The dance section.').evaluate().isNotEmpty,
    description: 'the collection guide laid out',
  );
  for (var frame = 0; frame < 30; frame++) {
    if (find
                .descendant(
                  of: _view,
                  matching: find.byType(SingleChildScrollView),
                )
                .evaluate()
                .length ==
            1 &&
        _scroll(tester).position.isScrollingNotifier.value &&
        _scroll(tester).offset > 0) {
      return;
    }
    await tester.pump(const Duration(milliseconds: 16));
  }
  fail('The scroll to the heading never started animating.');
}

/// Opens the dance heading from Find ▸ All guides.
Future<void> _openByFind(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('user-guide-find-button')));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey('user-guide-find-field')),
    'add a dance',
  );
  await tester.pumpAndSettle();
  final allGuides = find.text('All guides');
  await tester.tap(allGuides);
  await tester.pumpAndSettle();
  final row = find.byKey(
    const ValueKey('user-guide-find-heading-collection.md#add-a-dance'),
  );
  await pumpUntilFound(tester, row);
  await tester.pumpAndSettle();
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await _openedCollection(tester);
}

Future<void> _openedCollection(WidgetTester tester) async {
  await pumpUntil(
    tester,
    () => _title(tester) == 'Collection',
    description: 'the collection guide',
  );
  await tester.pumpAndSettle();
}

/// Window sizes: the desktop window the issue measured, and a phone.
const Size _desktop = Size(800, 600);
const Size _phone = Size(390, 844);

typedef _Case = ({String name, Size size, double textScale});

final List<_Case> _cases = [
  for (final (name, size) in [('800×600', _desktop), ('phone', _phone)])
    // 2.0× is Android's largest text; 3.12× is iOS's AX5.
    for (final scale in [1.0, 2.0, 2.35, 2.76, 3.12])
      (name: name, size: size, textScale: scale),
];

final ValueVariant<_Case> _variants = ValueVariant<_Case>(_cases.toSet());

void main() {
  setUp(rootBundle.clear);

  for (final (route, open) in [
    ('a link', _openByLink),
    ('Find ▸ All guides', _openByFind),
  ]) {
    group('A heading opened from $route', () {
      testWidgets('stays at the top while the screenshots above it load', (
        tester,
      ) async {
        final c = _variants.currentValue!;
        imageCache
          ..clear()
          ..clearLiveImages();
        final bundle = await _pumpGuide(
          tester,
          size: c.size,
          textScale: c.textScale,
        );
        await open(tester);
        expect(
          _imagesDrawn(tester),
          isFalse,
          reason: 'the screenshots have not loaded yet',
        );
        expect(_headingTop(tester), closeTo(_anchoredTop, 1));

        await _loadImages(tester, bundle);
        expect(
          _headingTop(tester),
          closeTo(_anchoredTop, 1),
          reason:
              'the heading is the reading point once the screenshots '
              'above it have loaded (${c.name}, ${c.textScale}×)',
        );
        expect(tester.takeException(), isNull);
      }, variant: _variants);

      testWidgets('with the screenshots already loaded, lands on it '
          'unchanged', (tester) async {
        final c = _variants.currentValue!;
        imageCache
          ..clear()
          ..clearLiveImages();
        final bundle = await _pumpGuide(
          tester,
          size: c.size,
          textScale: c.textScale,
        );
        // Warm the cache: open the guide once, let its screenshots load,
        // and come back to the start.
        await _openByLink(tester);
        await _loadImages(tester, bundle);
        await tester.tap(find.byKey(const ValueKey('user-guide-back')));
        await pumpUntil(
          tester,
          () => _title(tester) == 'Start',
          description: 'back to the start guide',
        );
        await tester.pumpAndSettle();

        await open(tester);
        expect(_imagesDrawn(tester), isTrue, reason: 'a warm cache');
        expect(_headingTop(tester), closeTo(_anchoredTop, 1));
      }, variant: _variants);
    });
  }

  group('The reader scrolling while the screenshots load', () {
    for (final (how, scroll) in [
      (
        'a drag',
        (WidgetTester tester) async {
          await tester.drag(_view, const Offset(0, -150));
          await tester.pumpAndSettle();
        },
      ),
      (
        'a mouse wheel',
        (WidgetTester tester) async {
          final pointer = TestPointer(1, PointerDeviceKind.mouse);
          pointer.hover(tester.getCenter(_view));
          await tester.sendEventToBinding(pointer.scroll(const Offset(0, 150)));
          await tester.pumpAndSettle();
        },
      ),
    ]) {
      testWidgets('by $how lets go of the heading, and the page does not '
          'jump back', (tester) async {
        imageCache
          ..clear()
          ..clearLiveImages();
        final bundle = await _pumpGuide(tester, size: _desktop);
        await _openByLink(tester);
        final opened = _scroll(tester).offset;

        await scroll(tester);
        final left = _scroll(tester).offset;
        expect(left, greaterThan(opened + 100), reason: 'the reader scrolled');

        await _loadImages(tester, bundle);
        // The screenshots above push the text down; the view stays where
        // the reader left it rather than returning to the heading.
        expect(_scroll(tester).offset, closeTo(left, 0.5));
        expect(_headingTop(tester), greaterThan(_anchoredTop + 100));
      });
    }
  });

  group('While the scroll to the heading animates', () {
    testWidgets('screenshots that load meanwhile are made up for when it '
        'ends', (tester) async {
      imageCache
        ..clear()
        ..clearLiveImages();
      final bundle = await _pumpGuide(tester, size: _desktop);
      await _openByLinkMidAnimation(tester);
      await _loadImages(tester, bundle);
      expect(_headingTop(tester), closeTo(_anchoredTop, 1));
    });

    testWidgets('a drag lets go of the heading', (tester) async {
      imageCache
        ..clear()
        ..clearLiveImages();
      final bundle = await _pumpGuide(tester, size: _desktop);
      await _openByLinkMidAnimation(tester);
      await tester.drag(_view, const Offset(0, 150));
      await tester.pumpAndSettle();
      final left = _scroll(tester).offset;

      await _loadImages(tester, bundle);
      expect(_scroll(tester).offset, closeTo(left, 0.5));
      expect(_headingTop(tester), greaterThan(_anchoredTop + 100));
    });

    testWidgets('a scroll that takes it over, as a key does, lets go of the '
        'heading', (tester) async {
      imageCache
        ..clear()
        ..clearLiveImages();
      final bundle = await _pumpGuide(tester, size: _desktop);
      await _openByLinkMidAnimation(tester);
      // The keyboard's scroll actions move the view with an animation of
      // their own, which replaces the heading's without starting a new
      // scroll.
      final controller = _scroll(tester);
      final to = controller.offset + 400;
      unawaited(
        controller.position.moveTo(
          to,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeInOut,
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(to, 0.5));

      await _loadImages(tester, bundle);
      expect(controller.offset, closeTo(to, 0.5));
      expect(_headingTop(tester), isNot(closeTo(_anchoredTop, 1)));
    });
  });

  testWidgets('with Reduce motion on, the heading is held too', (tester) async {
    imageCache
      ..clear()
      ..clearLiveImages();
    final bundle = await _pumpGuide(tester, size: _desktop, reduceMotion: true);
    _followLink(tester);
    await pumpUntil(
      tester,
      () => _heading.evaluate().isNotEmpty,
      description: 'the collection guide laid out',
    );
    await tester.pump();
    // No animation: the view is already on the heading.
    expect(_scroll(tester).position.isScrollingNotifier.value, isFalse);
    expect(_headingTop(tester), closeTo(_anchoredTop, 1));
    await _loadImages(tester, bundle);
    expect(_headingTop(tester), closeTo(_anchoredTop, 1));
  });

  testWidgets('a touch that stops the scroll to the heading lets go of it', (
    tester,
  ) async {
    imageCache
      ..clear()
      ..clearLiveImages();
    final bundle = await _pumpGuide(tester, size: _desktop);
    await _openByLinkMidAnimation(tester);
    final gesture = await tester.startGesture(tester.getCenter(_view));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final left = _scroll(tester).offset;
    expect(_headingTop(tester), greaterThan(_anchoredTop + 1));

    await _loadImages(tester, bundle);
    expect(_scroll(tester).offset, closeTo(left, 0.5));
  });

  for (final locale in const [Locale('fr'), Locale('de')]) {
    testWidgets('in ${locale.languageCode}, the heading stays at the top when '
        'the English-only notice above the guide reflows', (tester) async {
      imageCache
        ..clear()
        ..clearLiveImages();
      final bundle = await _pumpGuide(tester, size: _desktop, locale: locale);
      final notice = find.byKey(const ValueKey('user-guide-english-only'));
      _followLink(tester);
      await _openedCollection(tester);
      await _loadImages(tester, bundle);
      expect(_headingTop(tester), closeTo(_anchoredTop, 1));
      final wide = tester.getSize(notice).height;

      // The window narrows and the text grows: the notice wraps onto more
      // lines, moving the guide below it down.
      await _pumpApp(
        tester,
        bundle,
        size: _phone,
        textScale: 3.12,
        locale: locale,
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(notice).height, greaterThan(wide + 20));
      expect(_headingTop(tester), closeTo(_anchoredTop, 1));
    });
  }
}
