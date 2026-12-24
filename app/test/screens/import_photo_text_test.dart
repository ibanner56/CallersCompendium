import 'dart:typed_data';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/callersbox_online.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_app/src/data/photo_capture.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/text_recognition.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../figures_support.dart';
import '../support/dropdown.dart';
import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// Import ▸ **From a photo of text…**: a picture's text, corrected by the
/// user, read and imported as a text file is (#2330). No network.

const _cardText = '''
Rory's Reel
by Pat Example
Formation: Becket (CW)
A1 (8) Neighbor balance & swing
(8) Long lines forward and back''';

class _FakeRecognizer implements TextRecognitionService {
  _FakeRecognizer({this.failure});

  final TextRecognitionFailure? failure;

  @override
  Future<TextRecognitionAvailability> availability(
    List<String> languages,
  ) async => TextRecognitionAvailability(languages: languages);

  @override
  Future<String> recognize(
    Uint8List bytes, {
    required List<String> languages,
  }) async {
    if (failure case final reason?) throw TextRecognitionException(reason);
    return _cardText;
  }
}

class _FakeCamera implements PhotoCaptureService {
  @override
  Future<Uint8List?> takePhoto({required int maxBytes}) async =>
      Uint8List.fromList([1, 2, 3]);
}

Finder _key(String key) => find.byKey(ValueKey(key));

final _open = _key('import-photo-text');
final _fromImage = _key('import-photo-text-from-image');
final _takePhoto = _key('import-photo-text-take-photo');
final _field = _key('import-photo-text-field');
final _review = _key('import-photo-text-review');

void main() {
  final l10n = AppLocalizationsEn();

  Future<CompendiumRepositories> pumpImport(
    WidgetTester tester, {
    required TextRecognitionService? recognizer,
    PhotoCaptureService? camera,
    List<ImportSource>? sources,
    SharedBundleImport? sharedBundle,
    ImportFilePicker? filePicker,
    VoidCallback? onClose,
    bool isActive = true,
    Size size = const Size(1000, 2400),
    TextScaler textScaler = TextScaler.noScaling,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repos = openTestRepositories();
    final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
    addTearDown(dialect.dispose);
    Future<String> noNetwork(String url) async =>
        throw StateError('no network while importing a photo');
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        // Above the navigator, so the sheet sees the fakes too.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: RepositoriesScope(
            repositories: repos,
            child: ActiveDialectScope(
              notifier: dialect,
              child: PhotoCaptureScope(
                service: camera,
                child: TextRecognitionScope(
                  service: recognizer,
                  pickImage: () async =>
                      (name: 'card.jpg', bytes: Uint8List.fromList([1, 2, 3])),
                  child: child!,
                ),
              ),
            ),
          ),
        ),
        // A route under the import screen, so its back arrow is there.
        initialRoute: '/import',
        routes: {
          '/': (_) => const Scaffold(body: Text('home')),
          '/import': (_) => ImportReviewScreen(
            sources: sources ?? defaultImportSources(),
            fetcher: noNetwork,
            sharedBundle: sharedBundle,
            filePicker: filePicker,
            onClose: onClose,
            isActive: isActive,
            onlineService: CallersBoxOnline(jsonFetcher: noNetwork),
          ),
        },
      ),
    );
    await tester.pumpAndSettle();
    return repos;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(_field).controller!.text;

  testWidgets('a photo of a card imports the whole dance, as corrected', (
    tester,
  ) async {
    final repos = await pumpImport(
      tester,
      recognizer: _FakeRecognizer(),
      camera: _FakeCamera(),
    );
    // Offered on the source the screen opens on, not only for text files.
    expect(find.text(l10n.importPhotoText), findsOneWidget);
    await tap(tester, _open);
    expect(tester.widget<ButtonStyleButton>(_review).onPressed, isNull);
    await tap(tester, _takePhoto);
    expect(fieldText(tester), _cardText);
    await tester.enterText(
      _field,
      _cardText.replaceFirst("Rory's Reel", "Rory's Own Reel"),
    );
    await tester.pumpAndSettle();
    await tap(tester, _review);

    expect(find.text(l10n.importTextMapTitle), findsOneWidget);
    expect(await repos.dances.listAll(), isEmpty);
    await chooseType(tester);
    await tap(tester, _key('csv-continue'));
    await tap(tester, _key('import-commit-button'));

    final dance = (await repos.dances.listAll()).single;
    expect(dance.title, "Rory's Own Reel");
    expect(dance.formation.shape, FormationShape.becketCw);
    expect(figuresOf(dance), hasLength(2));
    expect(figuresOf(dance).where((f) => f.isCustom), isEmpty);
  });

  testWidgets('after Back the text is kept to correct again, until Clear', (
    tester,
  ) async {
    await pumpImport(tester, recognizer: _FakeRecognizer());
    await tap(tester, _open);
    await tap(tester, _fromImage);
    await tap(tester, _review);
    await tap(tester, _key('csv-back'));

    expect(find.text(l10n.importPhotoTextChosen), findsOneWidget);
    await tap(tester, _open);
    expect(fieldText(tester), _cardText);
    // Unchanged text closes without a question.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(_field, findsNothing);
    await tap(tester, _key('import-usr-chosen-clear'));
    await tap(tester, _open);
    expect(fieldText(tester), isEmpty);
  });

  testWidgets('Cancel changes nothing', (tester) async {
    await pumpImport(tester, recognizer: _FakeRecognizer());
    await tap(tester, _open);
    await tap(tester, _fromImage);
    await tap(tester, _key('import-photo-text-cancel'));
    expect(_key('import-url-field'), findsOneWidget);
    expect(find.text(l10n.importPhotoTextChosen), findsNothing);
  });

  testWidgets('a tap outside asks before losing the text', (tester) async {
    await pumpImport(tester, recognizer: _FakeRecognizer());
    await tap(tester, _open);
    await tap(tester, _fromImage);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text(l10n.commonDiscardChangesTitle), findsOneWidget);
    await tap(tester, _key('discard-cancel'));
    expect(fieldText(tester), _cardText);
  });

  testWidgets('a second picture goes after the corrected text', (tester) async {
    await pumpImport(tester, recognizer: _FakeRecognizer());
    await tap(tester, _open);
    await tester.enterText(_field, 'The front, corrected\n\n');
    await tester.pumpAndSettle();
    await tap(tester, _fromImage);
    expect(fieldText(tester), 'The front, corrected\n$_cardText');
  });

  testWidgets('leaving from Map labels asks before losing the text', (
    tester,
  ) async {
    await pumpImport(tester, recognizer: _FakeRecognizer());
    await tap(tester, _open);
    await tap(tester, _fromImage);
    await tap(tester, _review);
    await tap(tester, find.byType(BackButton));
    expect(find.text(l10n.commonDiscardChangesTitle), findsOneWidget);
    await tap(tester, _key('discard-cancel'));
    expect(find.text(l10n.importTextMapTitle), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    await tap(tester, _key('discard-confirm'));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('while another screen is in front, Back is not held up', (
    tester,
  ) async {
    await pumpImport(tester, recognizer: _FakeRecognizer(), isActive: false);
    await tap(tester, _open);
    await tap(tester, _fromImage);
    await tap(tester, _review);
    await tap(tester, find.byType(BackButton));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the embedded Close asks too', (tester) async {
    var closed = 0;
    await pumpImport(
      tester,
      recognizer: _FakeRecognizer(),
      onClose: () => closed++,
    );
    await tap(tester, _open);
    await tap(tester, _fromImage);
    await tap(tester, _review);
    await tap(tester, _key('import-close'));
    expect(closed, 0);
    await tap(tester, _key('discard-confirm'));
    expect(closed, 1);
  });

  testWidgets('another source keeps the text for the sheet', (tester) async {
    await pumpImport(tester, recognizer: _FakeRecognizer());
    await tap(tester, _open);
    await tap(tester, _fromImage);
    await tap(tester, _review);
    await tap(tester, _key('csv-back'));
    await pickDropdownEntry(tester, _key('import-source-select'), 'ContraDB');
    expect(find.text(l10n.importPhotoTextChosen), findsNothing);
    await tap(tester, _open);
    expect(fieldText(tester), _cardText);
  });

  testWidgets('a file and a photo replace each other', (tester) async {
    await pumpImport(
      tester,
      recognizer: _FakeRecognizer(),
      filePicker: () async => PickedImportFile(
        name: 'dances.txt',
        bytes: Uint8List.fromList('Other Dance\nA1 (8) Circle left'.codeUnits),
      ),
    );
    Future<void> photo() async {
      await tap(tester, _open);
      await tap(tester, _fromImage);
      await tap(tester, _review);
      await tap(tester, _key('csv-back'));
    }

    Future<void> file() async {
      await pickDropdownEntry(tester, _key('import-source-select'), 'ContraDB');
      await tap(tester, _key('import-choose-file'));
    }

    await file();
    expect(find.text('dances.txt'), findsOneWidget);
    await photo();
    expect(find.text('dances.txt'), findsNothing);
    expect(find.text(l10n.importPhotoTextChosen), findsOneWidget);
    await file();
    expect(find.text('dances.txt'), findsOneWidget);
    expect(find.text(l10n.importPhotoTextChosen), findsNothing);
    await tap(tester, _open);
    expect(fieldText(tester), isEmpty);
  });

  // The first needs no photo: any file chosen after going back from a shared
  // file was refused as not a share file.
  for (final fromPhoto in [false, true]) {
    testWidgets('a shared file left in the text box does not take over '
        '${fromPhoto ? "a photo's text" : 'a chosen text file'}', (
      tester,
    ) async {
      final archive = CompendiumArchive(exportedAt: DateTime.utc(2026, 7, 15));
      final repos = await pumpImport(
        tester,
        recognizer: _FakeRecognizer(),
        filePicker: () async => PickedImportFile(
          name: 'rory.txt',
          bytes: Uint8List.fromList(_cardText.codeUnits),
        ),
        sharedBundle: SharedBundleImport(
          json: encodeArchive(archive),
          archive: archive,
          entityCount: 0,
        ),
      );
      await tap(tester, _key('import-back-to-input'));
      if (fromPhoto) {
        await tap(tester, _open);
        await tap(tester, _fromImage);
        await tap(tester, _review);
      } else {
        await tap(tester, _key('import-choose-file'));
        await tap(tester, _key('import-continue'));
      }
      await chooseType(tester);
      await tap(tester, _key('csv-continue'));
      await tap(tester, _key('import-commit-button'));
      expect((await repos.dances.listAll()).single.title, "Rory's Reel");
    });
  }

  testWidgets('a picture with no text says so and imports nothing', (
    tester,
  ) async {
    await pumpImport(
      tester,
      recognizer: _FakeRecognizer(failure: TextRecognitionFailure.noText),
    );
    await tap(tester, _open);
    await tap(tester, _fromImage);
    expect(find.text(l10n.figureTextSheetImageNoText), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(_review).onPressed, isNull);
  });

  testWidgets('not offered where the device cannot read a picture', (
    tester,
  ) async {
    await pumpImport(tester, recognizer: null);
    expect(_key('import-choose-file'), findsOneWidget);
    expect(_open, findsNothing);
  });

  testWidgets('not offered without the text file source', (tester) async {
    await pumpImport(
      tester,
      recognizer: _FakeRecognizer(),
      sources: [
        for (final source in defaultImportSources())
          if (source.kind != ImportSourceKind.textDocument) source,
      ],
    );
    expect(_key('import-choose-file'), findsOneWidget);
    expect(_open, findsNothing);
  });

  testWidgets('the sheet fits a small phone at twice the text size', (
    tester,
  ) async {
    await pumpImport(
      tester,
      recognizer: _FakeRecognizer(),
      camera: _FakeCamera(),
      size: const Size(320, 568),
      textScaler: const TextScaler.linear(2),
    );
    await tester.scrollUntilVisible(
      _open,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, _open);
    await tap(tester, _takePhoto);
    expect(fieldText(tester), _cardText);
    await tap(tester, _review);
    expect(find.text(l10n.importTextMapTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Answers the map-labels step's question for a dance with no Type.
Future<void> chooseType(WidgetTester tester) async {
  final field = find.byKey(const ValueKey('csv-default-form'));
  expect(field, findsOneWidget, reason: 'a file that gives no type asks');
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const ValueKey('csv-default-form-option-contra')).last,
  );
  await tester.pumpAndSettle();
}
