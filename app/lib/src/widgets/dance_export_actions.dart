import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';
import '../data/calling_card_settings_scope.dart';
import '../export/calling_card_pdf.dart';
import '../export/dance_pdf.dart';
import '../export/dance_code.dart';
import '../export/dance_share_bundle.dart';
import '../export/dance_source_lines.dart';
import '../export/export_labels_l10n.dart';
import '../export/json_export.dart';
import '../export/share_file.dart';
import '../utils/safe_name.dart';
import 'calling_card_print.dart';
import 'dance_code_view.dart';
import 'export_guard.dart';

/// Hands the shareable card to the OS share sheet. Defaults to
/// [SharePlus.instance.share]; overridable so tests can force a failure.
typedef ShareInvoker = Future<void> Function(ShareParams params);

/// Hands a generated PDF to the OS print/save dialog. Defaults to
/// [Printing.layoutPdf]; overridable so tests can force a failure.
typedef PdfLayouter =
    Future<void> Function({
      required String name,
      required LayoutCallback onLayout,
    });

/// The dance export actions, implemented once for both the wide-layout
/// [DanceExportMenu] and the phone-width overflow menu in `DanceDetailScreen`.
///
/// The two surfaces used to carry their own copies of this wiring, which drifted
/// apart (#1395). Each method runs inside [guardExport] and takes the
/// [ScaffoldMessengerState] and [AppLocalizations] the caller resolved before
/// calling, so no method other than [exportJson] reads an inherited widget
/// after an `await`. (Where that happens differs by surface: the wide menu
/// resolves them in `onSelected`, once the popup has closed; the overflow menu
/// resolves them when it builds, before its `onTap`s fire.) [exportJson] is the
/// exception: it also takes a [BuildContext] for the JSON choice dialog and,
/// once the dialog closes, `JsonExportDelivery.deliver` re-reads the messenger
/// and localizations from it, guarded by `context.mounted`.
///
/// Diagnostic `source:` tags are `dance_export_actions.<method>`.
class DanceExportActions {
  const DanceExportActions({
    required this.dance,
    required this.dialect,
    required this.authorNames,
    this.interpreterNames = const [],
    required this.formationLabel,
    required this.statusLabel,
    required this.canonicalizeDiscouragedTerms,
    required this.numberedPartHeadings,
    this.levelLabel,
    this.renderer,
    this.choreographersById = const {},
    this.tagsById = const {},
    this.sourcesById = const {},
    this.customFieldsById = const {},
    this.difficultyLevelFor,
    this.userFigureFor,
    this.fields = DanceShareField.allExceptTunes,
    this.shareInvoker,
    this.bundleFileWriter,
    this.pdfLayouter,
    this.jsonExportDelivery,
    this.now,
  });

  final Dance dance;
  final Dialect dialect;
  final List<String> authorNames;

  /// The resolved names of whoever interpreted the dance; they print with
  /// the authors and never choose the dialect.
  final List<String> interpreterNames;
  final String formationLabel;
  final String statusLabel;
  final String? levelLabel;
  final FigureRenderer? renderer;
  final bool canonicalizeDiscouragedTerms;

  /// Whether what prints shows numbered headings as `Part 2`
  /// (`NumberedPartHeadingsScope`). What is shared or copied can be read back,
  /// so it keeps the author's words.
  final bool numberedPartHeadings;

  /// Which non-figures fields appear on the exported card (issue #1434).
  final Set<DanceShareField> fields;
  final Map<String, Choreographer> choreographersById;
  final Map<String, Tag> tagsById;
  final Map<String, PublishedSource> sourcesById;
  final Map<String, CustomFieldDef> customFieldsById;
  final DifficultyLevel? Function(String id)? difficultyLevelFor;

  /// Finds one of the user's own new figures by id, so the `.ccshare` and
  /// JSON bundles carry each one the dance uses (#1023). Without it, they
  /// carry none.
  final UserGlossaryEntry? Function(String id)? userFigureFor;

  /// Test seam for the share call; defaults to [SharePlus.instance.share]. Not
  /// used on platforms where [isBundleShareUnsupported] (Linux) routes the file
  /// actions to Save As.
  final ShareInvoker? shareInvoker;

  /// Test seam for staging a share file.
  final BundleFileWriter? bundleFileWriter;

  /// Test seam for the print/save call; defaults to [Printing.layoutPdf].
  final PdfLayouter? pdfLayouter;

  /// Shared JSON delivery seam. When absent, [shareInvoker] and
  /// [bundleFileWriter] are used for Share while Save, Copy, and the choice
  /// dialog use defaults. Its `saveInvoker` also receives the `.ccshare` bundle
  /// on platforms where [isBundleShareUnsupported] turns the bundle action into
  /// Save As.
  final JsonExportDelivery? jsonExportDelivery;

  /// Clock for the `exportedAt` stamp in the share bundle; defaults to the
  /// system clock. A seam so a test can fix it and compare a bundle byte for
  /// byte.
  final DateTime Function()? now;

  String _plainText(AppLocalizations l10n) => danceToPlainText(
    dance,
    dialect: dialect,
    authorNames: authorNames,
    interpreterNames: interpreterNames,
    formationLabel: formationLabel,
    levelLabel: levelLabel,
    statusLabel: statusLabel,
    renderer: renderer,
    labels: danceExportLabels(l10n),
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    fields: fields,
    sourceLines: _sourceLines(l10n),
  );

  List<String> _sourceLines(AppLocalizations l10n) =>
      danceSourceLines(l10n, dance, (id) => sourcesById[id]);

  ({String json, String fileName}) _buildBundle({required String extension}) {
    final json = buildDanceShareBundle(
      dance,
      choreographerFor: (id) => choreographersById[id],
      tagFor: (id) => tagsById[id],
      publishedSourceFor: (id) => sourcesById[id],
      customFieldFor: (id) => customFieldsById[id],
      difficultyLevelFor: difficultyLevelFor,
      userFigureFor: userFigureFor,
      now: now?.call(),
    );
    final fileName = danceShareBundleFileName(
      dance.title,
      extension: extension,
    );
    return (json: json, fileName: fileName);
  }

  JsonExportDelivery get _jsonDelivery {
    final delivery = jsonExportDelivery;
    if (delivery == null) {
      return JsonExportDelivery(
        shareInvoker: shareInvoker,
        bundleFileWriter: bundleFileWriter,
      );
    }
    return JsonExportDelivery(
      choicePicker: delivery.choicePicker,
      saveInvoker: delivery.saveInvoker,
      clipboardWriter: delivery.clipboardWriter,
      shareInvoker: delivery.shareInvoker ?? shareInvoker,
      bundleFileWriter: delivery.bundleFileWriter ?? bundleFileWriter,
    );
  }

  /// Shares the plain-text card through the OS share sheet.
  Future<void> shareText(
    ScaffoldMessengerState messenger,
    AppLocalizations l10n, {
    Rect? origin,
  }) => guardExport(messenger, l10n.exportShareDanceError, () async {
    final share = shareInvoker ?? SharePlus.instance.share;
    await share(
      ShareParams(
        text: _plainText(l10n),
        subject: dance.title,
        sharePositionOrigin: origin,
      ),
    );
  }, source: 'dance_export_actions.shareText');

  /// Copies the plain-text card to the clipboard and confirms with a SnackBar.
  Future<void> copyText(
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
  ) => guardExport(messenger, l10n.exportDanceError, () async {
    await Clipboard.setData(ClipboardData(text: _plainText(l10n)));
    messenger.showSnackBar(SnackBar(content: Text(l10n.exportDanceCopied)));
  }, source: 'dance_export_actions.copyText');

  /// Shares the `.ccshare` dance file, or saves it where the platform's share
  /// sheet cannot carry files ([isBundleShareUnsupported]).
  Future<void> shareBundle(
    ScaffoldMessengerState messenger,
    AppLocalizations l10n, {
    Rect? origin,
  }) => guardExport(messenger, l10n.exportShareDanceError, () async {
    final bundle = _buildBundle(extension: danceShareBundleExtension);
    final result = await shareOrSaveBundleFile(
      json: bundle.json,
      fileName: bundle.fileName,
      subject: dance.title,
      origin: origin,
      shareInvoker: shareInvoker,
      bundleFileWriter: bundleFileWriter,
      saveInvoker: jsonExportDelivery?.saveInvoker,
    );
    announceBundleSaved(messenger, l10n, result);
  }, source: 'dance_export_actions.shareBundle');

  /// Shows the dance as a full-screen QR code (#2334), or, when the dance is
  /// too long for one, says so and offers the dance file instead.
  ///
  /// The code holds the same bundle [shareBundle] sends ([_buildBundle]), so it
  /// carries the same privacy filtering: this builds no second copy.
  /// [navigator] is resolved by the caller before any menu closes, as the
  /// messenger is. Nothing here touches the network.
  Future<void> showCode(
    NavigatorState navigator,
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
  ) => guardExport(messenger, l10n.exportShowCodeError, () async {
    final bundle = _buildBundle(extension: danceShareBundleExtension);
    final plan = planDanceCode(bundle.json);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => switch (plan) {
          DanceCodeShown() => DanceCodeScreen(plan: plan, title: dance.title),
          DanceCodeTooLong() => DanceCodeTooLongScreen(
            title: dance.title,
            onShareFile: (origin) =>
                shareBundle(messenger, l10n, origin: origin),
          ),
        },
      ),
    );
  }, source: 'dance_export_actions.showCode');

  /// Builds the plain-JSON export, asks the user how to deliver it (Save, Copy
  /// or Share), then delivers it. [context] is used for the choice dialog and
  /// for `context.mounted` after it closes.
  Future<void> exportJson(
    BuildContext context,
    ScaffoldMessengerState messenger,
    AppLocalizations l10n, {
    Rect? origin,
  }) => guardExport(messenger, l10n.exportJsonShareError, () async {
    final bundle = _buildBundle(extension: danceShareJsonExtension);
    await _jsonDelivery.deliver(
      context,
      json: bundle.json,
      fileName: bundle.fileName,
      subject: dance.title,
      sharePositionOrigin: origin,
      source: 'dance_export_actions.exportJson',
    );
  }, source: 'dance_export_actions.exportJson');

  /// Hands a generated PDF to the OS print/save dialog.
  Future<void> exportPdf(
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
  ) => guardExport(messenger, l10n.exportDanceError, () async {
    final layoutPdf = pdfLayouter ?? Printing.layoutPdf;
    // Resolved before the layout call: `onLayout` can run after further
    // internal awaits (font loading) or more than once.
    final labels = danceExportLabels(l10n);
    await layoutPdf(
      name: sanitizeExportName(dance.title, fallback: 'dance'),
      onLayout: (format) => buildDancePdf(
        numberedPartHeadings ? danceWithNumberedPartHeadings(dance) : dance,
        dialect: dialect,
        authorNames: authorNames,
        interpreterNames: interpreterNames,
        formationLabel: formationLabel,
        levelLabel: levelLabel,
        statusLabel: statusLabel,
        renderer: renderer,
        labels: labels,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        fields: fields,
        sourceLines: _sourceLines(l10n),
        // The paper the print dialog chose, not the builder's A4 default.
        pageFormat: format,
      ),
    );
  }, source: 'dance_export_actions.exportPdf');

  /// Prints the dance as one calling card, sized and laid out by [settings]
  /// (Settings › Experimental › Calling cards).
  Future<void> printCallingCard(
    ScaffoldMessengerState messenger,
    AppLocalizations l10n,
    CallingCardSettings settings,
  ) => printCallingCards(
    messenger: messenger,
    l10n: l10n,
    jobName: sanitizeExportName(dance.title, fallback: 'dance'),
    entries: [
      CallingCardEntry(
        dance: dance,
        labels: (
          authorNames: authorNames,
          interpreterNames: interpreterNames,
          formationLabel: formationLabel,
          levelLabel: levelLabel,
          statusLabel: statusLabel,
          sourceLines: _sourceLines(l10n),
        ),
      ),
    ],
    settings: settings,
    // [dialect] is already this dance's form's.
    dialects: DialectsByForm.all(dialect),
    renderer: renderer,
    fields: fields,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    numberedPartHeadings: numberedPartHeadings,
    failureMessage: l10n.exportDanceError,
    source: 'dance_export_actions.printCallingCard',
    pdfLayouter: pdfLayouter,
  );
}
