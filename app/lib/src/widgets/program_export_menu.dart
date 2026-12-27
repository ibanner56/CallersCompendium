import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

export '../export/share_file.dart';

import '../../l10n/app_localizations.dart';
import '../data/date_format_scope.dart';
import '../data/regional_formats.dart';
import '../data/user_figures_scope.dart';
import '../data/active_dialect_scope.dart';
import '../data/calling_card_settings_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/dance_share_fields_scope.dart';
import '../data/numbered_part_headings_scope.dart';
import '../data/set_list_share_scope.dart';
import '../export/calling_card_pdf.dart';
import '../export/dance_card_labels.dart';
import '../export/export_labels_l10n.dart';
import '../export/program_calendar_export.dart';
import '../export/program_pdf.dart';
import '../export/program_share_bundle.dart';
import '../export/json_export.dart';
import '../export/share_sanitization.dart';
import '../export/share_file.dart';
import '../search/facet_labels.dart';
import '../theme/state_fills.dart';
import '../utils/safe_name.dart';
import '../utils/slot_dance_title.dart';
import 'calling_card_print.dart';
import 'calling_card_sheets_prompt_dialog.dart';
import 'export_guard.dart';
import 'program_figures_prompt_dialog.dart';
import 'venue_contact_share_dialog.dart';

/// Actions offered by the [ProgramExportMenu].
enum _ExportAction {
  shareText,
  shareBundle,
  copyText,
  shareJson,
  pdf,
  calendar,
  callingCards,
}

/// Hands the shareable set list to the OS share sheet. Defaults to
/// [SharePlus.instance.share]; overridable so tests can force a failure.
typedef ShareInvoker = Future<void> Function(ShareParams params);

/// Hands a generated PDF to the OS print/save dialog. Defaults to
/// [Printing.layoutPdf]; overridable so tests can force a failure.
typedef PdfLayouter =
    Future<void> Function({
      required String name,
      required LayoutCallback onLayout,
    });

/// A labeled, keyboard-reachable export control for a [Program] (ROADMAP §4.3).
///
/// Renders a [PopupMenuButton] (icon + tooltip "Export") with these actions:
/// - **Share set list (text)** — the emailable plain-text set list, via the OS
///   share sheet (`share_plus`, text sharing is supported on all platforms).
/// - **Share (program + dances)** — the self-contained `.ccshare` bundle, which
///   the recipient's copy of the app opens directly.
/// - **Copy set list** — copies the set-list text to the clipboard; an
///   always-available fallback where a share target is unavailable.
/// - **Export as JSON** — the *same* bundle payload named `.json` (issue #853),
///   for a recipient without the app, an email attachment, or plain inspection.
/// - **Export / print PDF** — hands a generated PDF to the OS print/save dialog
///   (`printing`, all platforms including Linux).
/// - **Add to calendar (.ics)** — only when the program has an event date, past
///   or upcoming: one `VEVENT` through [CalendarExportDelivery] (issue #2351),
///   which asks before including the venue's address.
/// - **Print calling cards** — only while Settings › Experimental › Calling
///   cards is on, and gated on [danceFor] like the file actions: one small
///   card per dance, in output order, each alternate after its primary, and
///   numbered as the set list numbers them ([callingCardPlaces]). It first
///   asks whether to tile the cards several to a page or print one per page
///   ([CallingCardSheetsPromptDialog]).
///
/// The two file actions are gated on [danceFor]: without a dance resolver there
/// is nothing to embed.
///
/// Titles for dance slots are resolved through [titleFor]; the event date is
/// formatted with the ambient [MaterialLocalizations].
class ProgramExportMenu extends StatelessWidget {
  const ProgramExportMenu({
    super.key,
    required this.program,
    required this.titleFor,
    this.venuesById = const {},
    this.danceFor,
    this.choreographerFor,
    this.authorNamesOverrideFor,
    this.interpreterNamesOverrideFor,
    this.tagFor,
    this.publishedSourceFor,
    this.customFieldFor,
    this.difficultyLevelFor,
    this.shareInvoker,
    this.bundleFileWriter,
    this.pdfLayouter,
    this.jsonExportDelivery,
    this.calendarExportDelivery,
    this.offerCalendarExport = true,
  });

  final Program program;
  final String? Function(String danceId) titleFor;

  /// Loaded venue records keyed by id, so a program that links a reusable
  /// [Venue] ([Program.venueId]) exports that venue's display label (and, in
  /// the PDF, its richer detail block) instead of the free-text [Program.venue].
  /// Only the linked venue need be present; defaults to empty, which preserves
  /// the free-text-only export behavior.
  final Map<String, Venue> venuesById;

  /// Resolves a slot's `danceId` to its full [Dance], so the "Share (program +
  /// dances)" action can embed every referenced dance in a self-contained
  /// bundle. When `null`, that action is omitted (there is nothing to embed).
  final Dance? Function(String danceId)? danceFor;

  /// Resolves a dance's author id to its full [Choreographer], so the "Share
  /// (program + dances)" action can embed the choreographers its bundled dances
  /// reference and author attribution survives the round-trip. Optional and
  /// best-effort: an unresolved id is simply omitted from the bundle.
  final Choreographer? Function(String id)? choreographerFor;

  /// A dance's author names, in credit order, when some of its authors are in
  /// Recently deleted and so are missing from [danceFor]'s author ids; null
  /// when the dance has no such author. Replaces the names [choreographerFor]
  /// gives, for the text and PDF exports only, and names only: the share bundle
  /// embeds author records, and a deleted author's record does not leave the
  /// device with a program (see [choreographerFor]).
  final List<String>? Function(String danceId)? authorNamesOverrideFor;

  /// A dance's interpreter names when some of its interpreters are in
  /// Recently deleted, as [authorNamesOverrideFor] is for its authors; null
  /// when it has no such interpreter.
  final List<String>? Function(String danceId)? interpreterNamesOverrideFor;

  /// Resolves the difficulty level of the dance with this id (dance-keyed, not
  /// level-keyed). Must cover every dance in the program, alternates included:
  /// the share bundle is complete regardless of `hideAlternates`.
  final DifficultyLevel? Function(String danceId)? difficultyLevelFor;

  /// Resolve the tags, published sources and custom-field definitions that the
  /// bundled dances reference. Strict, unlike [choreographerFor]: an unresolved
  /// id makes the share fail (nothing is written) instead of being skipped,
  /// because a missing custom-field definition means its `shareable` flag is
  /// unknown and a private value could otherwise leave the device. When `null`,
  /// nothing resolves, so a dance carrying any tag, source or custom-field
  /// value cannot be shared through this menu.
  final Tag? Function(String id)? tagFor;
  final PublishedSource? Function(String id)? publishedSourceFor;
  final CustomFieldDef? Function(String id)? customFieldFor;

  /// Test seam for the share call; defaults to [SharePlus.instance.share].
  /// Not used on platforms where [isBundleShareUnsupported] (Linux) routes the
  /// file actions to Save As.
  final ShareInvoker? shareInvoker;

  /// Test seam for the bundle temp-file write; defaults to
  /// [writeBundleTempFile].
  final BundleFileWriter? bundleFileWriter;

  /// Test seam for the print/save call; defaults to [Printing.layoutPdf].
  final PdfLayouter? pdfLayouter;

  /// Shared JSON delivery seam. When absent, the legacy share/file seams above
  /// are used for Share while Save, Copy, and the choice dialog use defaults.
  /// Its `saveInvoker` also receives the `.ccshare` bundle on platforms where
  /// [isBundleShareUnsupported] (Linux) turns the bundle action into Save As.
  final JsonExportDelivery? jsonExportDelivery;

  /// Test seam for "Add to calendar (.ics)"; defaults to the production
  /// dialogs and file delivery.
  final CalendarExportDelivery? calendarExportDelivery;

  /// Whether to offer "Add to calendar (.ics)" at all (it also needs an event
  /// date). The builder passes `false` while its [program] is not the stored
  /// one — never saved, or with unsaved edits — because the event's `UID`
  /// comes from the program's id and its `SEQUENCE` from its last save: an
  /// unsaved program has the placeholder id `draft`, so two new programs would
  /// share one `UID`.
  final bool offerCalendarExport;

  String _formatDate(BuildContext context, DateTime date) => formatEventDate(
    date,
    DateFormatScope.of(context),
    MaterialLocalizations.of(context),
    AppLocalizations.of(context),
  );

  /// Resolves a linked venue's display label for the **text** exports.
  ///
  /// [Venue.displayName] is `name, address1, city, stateProv, country`, so
  /// reading it straight off the stored record would put the venue's postal
  /// address — seven fields classified [EgressClass.deviceLocal] — into the
  /// shared/copied set list. The venue is therefore routed through
  /// [resolveSanitizedVenueLabelParts] (which applies [sanitizeVenueForShare]),
  /// exactly as the bundle and PDF builders do, and the label collapses to the
  /// venue's public name (issue #853). An unresolvable link falls back to the
  /// program's free-text venue, the same label the renderer would use anyway.
  ///
  /// No `include` set is threaded through: the six opt-in contact fields are
  /// not part of `displayName`, so there is nothing here for the consent dialog
  /// to grant, and the text export never prompts.
  String? _venueNameFor(String venueId) {
    return resolveSanitizedVenueLabelParts(venueId, program.venue, venuesById);
  }

  /// Resolves [danceId]'s author names via [danceFor] + [choreographerFor] —
  /// names only, never a [Choreographer] record (same privacy contract as
  /// the per-dance card at [_plainTextWithFigures]). Works for any dance the
  /// program references, not just the ones [_orderedExportDances] dedupes,
  /// so it also resolves a dance with no figures (issue #1434: this is what
  /// lets the author suffix reach a program whose dances have no figures at
  /// all, which the figures-appendix opt-in never could).
  List<String> _authorNamesFor(String danceId) {
    final dance = danceFor?.call(danceId);
    if (dance == null) return const [];
    final override = authorNamesOverrideFor?.call(danceId);
    if (override != null) return override;
    return [
      for (final id in dance.authorIds)
        if (choreographerFor?.call(id)?.name case final String name
            when name.isNotEmpty)
          name,
    ];
  }

  /// Resolves [dance]'s interpreter names via [choreographerFor], names only,
  /// as [_authorNamesFor] does, or [interpreterNamesOverrideFor] for a dance
  /// with an interpreter in Recently deleted.
  List<String> _interpreterNamesFor(Dance dance) =>
      interpreterNamesOverrideFor?.call(dance.id) ??
      [
        for (final id in dance.interpreterIds)
          if (choreographerFor?.call(id)?.name case final String name
              when name.isNotEmpty)
            name,
      ];

  /// Each slot's meter, key and tempo for the set list, such as
  /// "Meter: 6/8 · Key: G minor · Tempo: 112 BPM" (with "Counted in 2" after
  /// the meter where an English dance states other beats per bar, #2970), as
  /// the dance detail screen
  /// writes them ([tuneDetailsLabel]), when
  /// the Meter, key, tempo and Barnes share field is on; null, adding none, when it
  /// is off or nothing resolves a dance. The values go through the
  /// discouraged-term rendering, in each dance's own dialect.
  String? Function(String danceId)? _tuneDetailsFor(BuildContext context) {
    final resolveDance = danceFor;
    if (resolveDance == null ||
        !DanceShareFieldsScope.of(context).contains(DanceShareField.music)) {
      return null;
    }
    final l10n = AppLocalizations.of(context);
    final dialects = _dialects(context);
    final renderer = UserFiguresScope.rendererOf(context);
    final canonical = CanonicalDiscouragedTermsScope.of(context);
    return (danceId) {
      final dance = resolveDance(danceId);
      if (dance == null) return null;
      // The dialect the dance's own card uses (`dialectForDance`).
      final dialect = dialectForDance(
        dialects.wordingForDance(dance),
        title: dance.title,
        authorNames: _authorNamesFor(danceId),
      );
      return tuneDetailsLabel(
        l10n,
        dance,
        render: (value) => canonical
            ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(
                value,
                dialect,
              )
            : renderer.renderFreeText(value, dialect),
      );
    };
  }

  /// Names each slot's dance form in the set list when the program mixes
  /// forms, as the program screens do (ADR-006 S5); null, naming none, when
  /// its dances share one form or none resolves. A dance in Recently deleted
  /// counts for nothing and names no form, as on the program screens.
  String? Function(String danceId)? _formLabelFor(AppLocalizations l10n) {
    final resolveDance = danceFor;
    if (resolveDance == null) return null;
    final forms = <DanceForm>{
      for (final slot in program.slots)
        if (slot.danceId case final id?)
          if (resolveDance(id) case final dance? when !dance.isDeleted)
            dance.form,
    };
    if (forms.length < 2) return null;
    return (danceId) => switch (resolveDance(danceId)) {
      final dance? when !dance.isDeleted => danceFormLabel(l10n, dance.form),
      _ => null,
    };
  }

  /// The dialect of each dance form, or the app defaults when no scope is
  /// mounted (only in tests).
  static DialectsByForm _dialects(BuildContext context) =>
      ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults;

  /// The shareable set-list text, under the Program › Sharing toggles. Only the
  /// text actions (share, copy) go through here; the `.ccshare`/JSON bundle and
  /// the PDF carry the program whole.
  String _plainText(BuildContext context) {
    final share = SetListShareOptions.of(context);
    return programToPlainText(
      program,
      includeTitle: share.includeTitle,
      includeCallerBand: share.includeCallerBand,
      includeDateVenue: share.includeDateVenue,
      titleFor: titleFor,
      venueNameFor: _venueNameFor,
      formatDate: (d) => _formatDate(context, d),
      formatTime: (m) => formatTimeOfDay(
        m,
        AppLocalizations.of(context),
        use24Hour: use24HourClockOf(context),
      ),
      labels: programExportLabels(AppLocalizations.of(context)),
      renderer: FigureRenderer(shippedTaxonomies.anyForm),
      // The set list's own text (slot notes) has no dance form: contra's.
      dialect: _dialects(context).forForm(DanceForm.contra),
      canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(context),
      authorNamesFor:
          DanceShareFieldsScope.of(context).contains(DanceShareField.authors)
          ? _authorNamesFor
          : null,
      formLabelFor: _formLabelFor(AppLocalizations.of(context)),
      tuneDetailsFor: _tuneDetailsFor(context),
    );
  }

  /// Walks [program.outputGrouped] and yields every primary and alternate dance
  /// that can be resolved via [danceFor], in slot order, deduped by dance id.
  /// Alternates are tagged `isAlternate: true` so callers can label them.
  ///
  /// Mirrors the approach validated in PR #896 (`_orderedExportDances`), which
  /// reuses the grouped output rather than walking raw slots.
  List<({Dance dance, bool isAlternate})> _orderedExportDances() {
    final resolveDance = danceFor;
    if (resolveDance == null) return const [];
    return orderedProgramExportDances(program, resolveDance);
  }

  /// Returns `true` if any dance reachable via [danceFor] in this program has a
  /// card body to append ([DanceCardContent.hasBody]): figures, or calling
  /// notes, a walkthrough, a hook or source citations among the selected
  /// fields. When `false` the
  /// "Include figures?" prompt is skipped and all text/PDF paths proceed as
  /// set-list-only.
  bool _hasFigures(Set<DanceShareField> fields) => _orderedExportDances().any(
    (e) => DanceCardContent.hasBody(e.dance, fields),
  );

  /// Asks whether to include figures in the current export.
  ///
  /// Returns `null` when the user cancels/dismisses (the caller MUST abort),
  /// `false` for "Set list only", `true` for "Set list and figures". When no
  /// dance has a card to append the prompt is skipped and `false` is returned
  /// immediately.
  Future<bool?> _figuresConsent(BuildContext context) async {
    if (!_hasFigures(DanceShareFieldsScope.of(context))) return false;
    return ProgramFiguresPromptDialog.show(context);
  }

  /// Resolves the display strings for [dance]'s card ([resolveDanceCardLabels])
  /// with this menu's resolvers: author names via [_authorNamesFor],
  /// interpreter names via [_interpreterNamesFor], the level via
  /// [difficultyLevelFor] and sources via [publishedSourceFor].
  DanceCardLabels _cardLabelsFor(
    BuildContext context,
    Dance dance, {
    required Dialect dialect,
    required FigureRenderer renderer,
  }) => resolveDanceCardLabels(
    AppLocalizations.of(context),
    dance,
    authorNames: _authorNamesFor(dance.id),
    interpreterNames: _interpreterNamesFor(dance),
    difficultyLevel: difficultyLevelFor?.call(dance.id),
    dialect: dialect,
    renderer: renderer,
    canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(context),
    sourceFor: (id) => publishedSourceFor?.call(id),
  );

  /// The set-list text with full dance cards appended — one [danceToPlainText]
  /// card per dance (primary then alternates, deduped), each preceded by a
  /// separator line and (for alternates) the "Alternate" label. The cards use
  /// the compact figure layout (`compactFigures`): no beat counts, and each
  /// phrase label on its own line above that phrase's figures.
  ///
  /// Uses [ActiveDialectScope] for dialect-aware rendering, each dance in its
  /// own form's dialect, falling back to [DialectsByForm.defaults] when no
  /// scope is mounted (the fallback is reachable only in tests; in the running
  /// app the scope is always provided — ruling 9).
  String _plainTextWithFigures(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final setList = _plainText(context);
    final danceLabels = danceExportLabels(l10n);
    final dialects = _dialects(context);
    final renderer = UserFiguresScope.rendererOf(context);
    final buf = StringBuffer(setList);
    final alternate = l10n.exportIncludeFiguresAlternate;
    final shareFields = DanceShareFieldsScope.of(context);
    for (final entry in _orderedExportDances()) {
      final dance = entry.dance;
      if (!DanceCardContent.hasBody(dance, shareFields)) continue;
      buf.writeln();
      // Mark alternates on the separator line so the title from
      // danceToPlainText appears exactly once (ruling 8: mark, not duplicate).
      buf.writeln(entry.isAlternate ? '--- $alternate' : '---');
      final dialect = dialects.wordingForDance(dance);
      final cardLabels = _cardLabelsFor(
        context,
        dance,
        dialect: dialect,
        renderer: renderer,
      );
      buf.writeln(
        danceToPlainText(
          dance,
          authorNames: cardLabels.authorNames,
          interpreterNames: cardLabels.interpreterNames,
          formationLabel: cardLabels.formationLabel,
          levelLabel: cardLabels.levelLabel,
          statusLabel: cardLabels.statusLabel,
          dialect: dialect,
          canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(
            context,
          ),
          renderer: renderer,
          labels: danceLabels,
          fields: shareFields,
          sourceLines: cardLabels.sourceLines,
          compactFigures: true,
        ),
      );
    }
    return buf.toString();
  }

  Future<void> _shareText(BuildContext context, Rect? origin) async {
    final includeFigures = await _figuresConsent(context);
    if (includeFigures == null) return;
    if (!context.mounted) return;
    final share = shareInvoker ?? SharePlus.instance.share;
    await share(
      ShareParams(
        text: includeFigures
            ? _plainTextWithFigures(context)
            : _plainText(context),
        // The subject line is the title too: leave it off with the title.
        subject: SetListShareOptions.of(context).includeTitle
            ? program.title
            : null,
        sharePositionOrigin: origin,
      ),
    );
  }

  /// Resolves the linked venue's contact-PII consent before an export flow.
  ///
  /// Returns the empty set (**proceed, no prompt**) when the program links no
  /// venue, or the venue has no populated contact fields — there is no contact
  /// PII to leak. Otherwise it shows the shared [VenueContactShareDialog] (rows
  /// unchecked by default) and returns the user's affirmative selection. A
  /// `null` result means the user cancelled/dismissed and the caller MUST
  /// **abort** the export (nothing shared or written). Shared by the
  /// share-bundle and PDF-export paths so both gate PII identically.
  Future<Set<VenueContactField>?> _venueContactConsent(
    BuildContext context,
  ) async {
    final venueId = program.venueId;
    final linkedVenue = venueId == null ? null : venuesById[venueId];
    if (linkedVenue == null ||
        populatedVenueContactFields(linkedVenue).isEmpty) {
      return const <VenueContactField>{};
    }
    return VenueContactShareDialog.show(context, venue: linkedVenue);
  }

  /// Writes a self-contained program-plus-referenced-dances bundle (the
  /// canonical [CompendiumArchive] JSON — see [buildProgramShareBundle]) to a
  /// temp file and hands it to the OS share sheet as a JSON [XFile].
  ///
  /// Serves **both** file-share actions. [extension] is the only difference
  /// between them: `.ccshare` (the default) binds the file to the app's
  /// exported UTI so a recipient's device opens it here, while `.json`
  /// (issue #853) leaves it a generic document for a recipient without the app,
  /// an email attachment, or plain inspection. The payload is byte-identical —
  /// there is deliberately no second encoder, so the two can never drift.
  ///
  /// The bundle *carries* the program plus the full definition of every dance
  /// its slots reference, together with the tags, sources and shareable
  /// custom-field definitions those dances use, and the receive side imports
  /// them. Custom fields marked not shareable are omitted, values included.
  Future<void> _shareBundle(
    BuildContext context,
    Rect? origin, {
    String extension = programShareBundleExtension,
  }) async {
    final bundle = await _buildBundle(context, extension: extension);
    if (bundle == null) return;

    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final result = await shareOrSaveBundleFile(
      json: bundle.json,
      fileName: bundle.fileName,
      subject: program.title,
      origin: origin,
      shareInvoker: shareInvoker,
      bundleFileWriter: bundleFileWriter,
      saveInvoker: jsonExportDelivery?.saveInvoker,
    );
    announceBundleSaved(messenger, l10n, result);
  }

  Future<({String json, String fileName})?> _buildBundle(
    BuildContext context, {
    required String extension,
  }) async {
    final resolveDance = danceFor;
    if (resolveDance == null) return null;

    // Gather the linked venue's contact-PII consent before building the bundle.
    // Contact fields are omit-by-default; a cancelled/dismissed dialog aborts
    // the share entirely (nothing leaves the device).
    final includeVenueContact = await _venueContactConsent(context);
    if (includeVenueContact == null) return null;
    if (!context.mounted) return null;

    final json = buildProgramShareBundle(
      program,
      danceFor: resolveDance,
      blankedDanceSlotText: AppLocalizations.of(
        context,
      ).programsBlankedDanceTitle,
      choreographerFor: choreographerFor ?? (_) => null,
      venueFor: (id) => venuesById[id],
      tagFor: tagFor ?? (_) => null,
      publishedSourceFor: publishedSourceFor ?? (_) => null,
      customFieldFor: customFieldFor ?? (_) => null,
      difficultyLevelFor: (dance) => difficultyLevelFor?.call(dance.id),
      userFigureFor: UserFiguresScope.entryLookupOf(context),
      includeVenueContact: includeVenueContact,
    );
    final fileName = programShareBundleFileName(
      program.title,
      extension: extension,
      eventDate: program.eventDate,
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

  Future<void> _exportJson(BuildContext context, Rect? origin) async {
    final bundle = await _buildBundle(
      context,
      extension: programShareJsonExtension,
    );
    if (bundle == null || !context.mounted) return;

    await _jsonDelivery.deliver(
      context,
      json: bundle.json,
      fileName: bundle.fileName,
      subject: program.title,
      sharePositionOrigin: origin,
      source: 'program_export_menu._guard',
    );
  }

  Future<void> _copyText(BuildContext context) async {
    final includeFigures = await _figuresConsent(context);
    if (includeFigures == null) return;
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(
      ClipboardData(
        text: includeFigures
            ? _plainTextWithFigures(context)
            : _plainText(context),
      ),
    );
    messenger.showSnackBar(SnackBar(content: Text(l10n.exportSetListCopied)));
  }

  Future<void> _exportPdf(BuildContext context) async {
    final localizations = MaterialLocalizations.of(context);
    final l10n = AppLocalizations.of(context);
    final labels = programExportLabels(l10n);
    final dateSetting = DateFormatScope.of(context);

    // Gate the venue's contact PII behind the same consent dialog the share
    // path uses. Contact fields are omit-by-default; a cancelled/dismissed
    // dialog aborts the export (no PDF is generated).
    final includeVenueContact = await _venueContactConsent(context);
    if (includeVenueContact == null) return;
    if (!context.mounted) return;

    // Ask whether to include figures. Skipped silently when no dance has any.
    final includeFigures = await _figuresConsent(context);
    if (includeFigures == null) return;
    if (!context.mounted) return;

    final List<({Dance dance, bool isAlternate})>? appendDances;
    final dialects = _dialects(context);
    final renderer = UserFiguresScope.rendererOf(context);
    if (includeFigures) {
      final numberedPartHeadings = NumberedPartHeadingsScope.of(context);
      appendDances = [
        for (final entry in _orderedExportDances())
          (
            dance: numberedPartHeadings
                ? danceWithNumberedPartHeadings(entry.dance)
                : entry.dance,
            isAlternate: entry.isAlternate,
          ),
      ];
    } else {
      appendDances = null;
    }

    // Resolve every context-dependent value up front (issue #1434): the PDF
    // builder's own `build` callback runs after further internal awaits
    // (font loading), so any BuildContext use must happen here, not inside a
    // closure captured for later — mirrors the existing eager `labels`/
    // `danceLabels` resolution just above.
    final shareFields = DanceShareFieldsScope.of(context);
    final canonicalizeDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    final resolvedAuthorNamesFor = shareFields.contains(DanceShareField.authors)
        ? _authorNamesFor
        : null;
    final formLabelFor = _formLabelFor(l10n);
    final use24Hour = use24HourClockOf(context);
    final tuneDetailsFor = _tuneDetailsFor(context);
    final cardLabelsById = <String, DanceCardLabels>{
      if (appendDances != null)
        for (final entry in appendDances)
          entry.dance.id: _cardLabelsFor(
            context,
            entry.dance,
            dialect: dialects.wordingForDance(entry.dance),
            renderer: renderer,
          ),
    };

    final layoutPdf = pdfLayouter ?? Printing.layoutPdf;
    await layoutPdf(
      name: programPdfJobName(
        program.title,
        fallback: 'program',
        eventDate: program.eventDate,
      ),
      onLayout: (format) => buildProgramPdf(
        program,
        titleFor: titleFor,
        venuesById: venuesById,
        includeVenueContact: includeVenueContact,
        formatDate: (d) => formatEventDate(d, dateSetting, localizations, l10n),
        formatTime: (m) => formatTimeOfDay(m, l10n, use24Hour: use24Hour),
        labels: labels,
        appendDances: appendDances,
        danceLabels: includeFigures ? danceExportLabels(l10n) : null,
        dialects: dialects,
        renderer: renderer,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        authorNamesFor: resolvedAuthorNamesFor,
        formLabelFor: formLabelFor,
        tuneDetailsFor: tuneDetailsFor,
        cardLabelsFor: appendDances == null
            ? null
            : (dance) => cardLabelsById[dance.id]!,
        fields: shareFields,
        // The paper the print dialog chose, not the builder's A4 default.
        pageFormat: format,
      ),
    );
  }

  /// One calling card per dance [_orderedExportDances] yields, numbered as
  /// the set list numbers it ([callingCardPlaces]); an alternate is labelled
  /// "Alternate" instead. [onSheets] is the answer to
  /// [CallingCardSheetsPromptDialog]: whether the cards tile several to a page.
  /// Resolves every context-dependent value before the print dialog's await,
  /// as [_exportPdf] does.
  Future<void> _printCallingCards(
    BuildContext context,
    ScaffoldMessengerState messenger, {
    required bool onSheets,
  }) {
    final l10n = AppLocalizations.of(context);
    final dialects = _dialects(context);
    final renderer = UserFiguresScope.rendererOf(context);
    final places = callingCardPlaces(
      program,
      l10n.exportIncludeFiguresAlternate,
    );
    final entries = [
      for (final entry in _orderedExportDances())
        CallingCardEntry(
          dance: entry.dance,
          number: places[entry.dance.id] ?? '',
          labels: _cardLabelsFor(
            context,
            entry.dance,
            dialect: dialects.wordingForDance(entry.dance),
            renderer: renderer,
          ),
        ),
    ];
    return printCallingCards(
      messenger: messenger,
      l10n: l10n,
      jobName: programPdfJobName(
        program.title,
        fallback: 'program',
        eventDate: program.eventDate,
      ),
      entries: entries,
      settings: CallingCardSettingsScope.of(
        context,
      ).copyWith(onSheets: onSheets),
      dialects: dialects,
      renderer: renderer,
      fields: DanceShareFieldsScope.of(context),
      canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(context),
      numberedPartHeadings: NumberedPartHeadingsScope.of(context),
      programTitle: program.title,
      failureMessage: l10n.exportSetListError,
      source: 'program_export_menu._printCallingCards',
      pdfLayouter: pdfLayouter,
    );
  }

  Future<void> _onSelected(BuildContext context, _ExportAction action) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    // Capture the button's screen position before any await: on desktop
    // `share_plus` needs a `sharePositionOrigin` to anchor the native share
    // popover, and the render tree may have moved on by the time the async
    // gap resumes. A null box (e.g. not yet laid out) degrades gracefully —
    // the share is still attempted, just without an anchor.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? (box.localToGlobal(Offset.zero) & box.size)
        : null;
    switch (action) {
      case _ExportAction.shareText:
        await guardExport(
          messenger,
          l10n.exportShareSetListError,
          () => _shareText(context, origin),
          source: 'program_export_menu._guard',
        );
      case _ExportAction.shareBundle:
        await guardExport(
          messenger,
          l10n.exportShareProgramError,
          () => _shareBundle(context, origin),
          source: 'program_export_menu._guard',
        );
      case _ExportAction.copyText:
        await _copyText(context);
      case _ExportAction.shareJson:
        await guardExport(
          messenger,
          l10n.exportJsonShareError,
          () => _exportJson(context, origin),
          source: 'program_export_menu._guard',
        );
      case _ExportAction.pdf:
        await guardExport(
          messenger,
          l10n.exportSetListError,
          () => _exportPdf(context),
          source: 'program_export_menu._guard',
        );
      case _ExportAction.calendar:
        await guardExport(
          messenger,
          l10n.exportCalendarShareError,
          () =>
              (calendarExportDelivery ?? const CalendarExportDelivery()).export(
                context,
                programs: [program],
                venuesById: venuesById,
                fileName: programCalendarFileName(program),
                subject: program.title,
                sharePositionOrigin: origin,
              ),
          source: 'program_export_menu._guard',
        );
      case _ExportAction.callingCards:
        // Asked each time: tiled on ordinary paper, or one card per page.
        // Cancelling prints nothing.
        final onSheets = await CallingCardSheetsPromptDialog.show(
          context,
          initialOnSheets: CallingCardSettingsScope.of(context).onSheets,
        );
        if (onSheets == null || !context.mounted) return;
        await _printCallingCards(context, messenger, onSheets: onSheets);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final callingCards =
        danceFor != null && CallingCardSettingsScope.of(context).enabled;
    return PopupMenuButton<_ExportAction>(
      style: menuButtonStyle(context),
      key: const ValueKey('program-export-menu'),
      tooltip: l10n.exportTooltip,
      icon: const Icon(Icons.ios_share),
      onSelected: (action) => _onSelected(context, action),
      itemBuilder: (context) => [
        PopupMenuItem<_ExportAction>(
          value: _ExportAction.shareText,
          child: ListTile(
            leading: const Icon(Icons.mail_outline),
            title: Text(l10n.exportShareSetListText),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        if (danceFor != null)
          PopupMenuItem<_ExportAction>(
            value: _ExportAction.shareBundle,
            child: ListTile(
              leading: Icon(
                isBundleShareUnsupported()
                    ? Icons.save_alt_outlined
                    : Icons.share_outlined,
              ),
              title: Text(
                isBundleShareUnsupported()
                    ? l10n.exportSaveProgramBundle
                    : l10n.exportShareProgramBundle,
              ),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        PopupMenuItem<_ExportAction>(
          value: _ExportAction.copyText,
          child: ListTile(
            leading: const Icon(Icons.copy_outlined),
            title: Text(l10n.exportCopySetList),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        // Sits between "Copy set list" and "Export / print PDF" (issue #853).
        // Gated on `danceFor` for the same reason as the bundle action above:
        // without a dance resolver there is nothing to embed.
        if (danceFor != null)
          PopupMenuItem<_ExportAction>(
            value: _ExportAction.shareJson,
            child: ListTile(
              leading: const Icon(Icons.data_object_outlined),
              title: Text(l10n.exportShareProgramJson),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        PopupMenuItem<_ExportAction>(
          value: _ExportAction.pdf,
          child: ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: Text(l10n.exportPrintPdf),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        // A calendar event needs a day: no date, no item (#2351).
        if (offerCalendarExport && program.eventDate != null)
          PopupMenuItem<_ExportAction>(
            key: const ValueKey('program-export-calendar'),
            value: _ExportAction.calendar,
            child: ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text(l10n.exportAddToCalendar),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (callingCards)
          PopupMenuItem<_ExportAction>(
            key: const ValueKey('program-export-calling-cards'),
            value: _ExportAction.callingCards,
            // Nothing to print until the program holds a dance.
            enabled: _orderedExportDances().isNotEmpty,
            child: ListTile(
              leading: const Icon(Icons.style_outlined),
              title: Text(l10n.exportPrintCallingCards),
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }
}

/// The dances a program export appends (the PDF's "Include figures" pages and
/// the text export's figures): every primary and alternate [resolveDance]
/// resolves, in slot order, deduped by id, alternates tagged. A dance is
/// tagged as its first slot is, so a leading alternate with no dance above it
/// (a group's primary that is itself an alternate) is tagged too, as its set
/// list line ("ALT: …") and calling card ([callingCardPlaces]) mark it.
///
/// A dance another device permanently deleted ([isBlankedDance]) is left out:
/// it has no figures, and its page would be titled "—". Its slot still reads
/// "Deleted dance" in the set list (maintainer decision, 2026-11-05, row 49 of
/// the follow-ups triage, option (a)).
List<({Dance dance, bool isAlternate})> orderedProgramExportDances(
  Program program,
  Dance? Function(String danceId) resolveDance,
) {
  final seen = <String>{};
  final result = <({Dance dance, bool isAlternate})>[];
  void add(String? id, {required bool isAlternate}) {
    if (id == null || !seen.add(id)) return;
    final dance = resolveDance(id);
    if (dance == null || isBlankedDance(dance)) return;
    result.add((dance: dance, isAlternate: isAlternate));
  }

  for (final group in program.outputGrouped) {
    add(group.primary.danceId, isAlternate: group.primary.isAlt);
    for (final alt in group.alternates) {
      add(alt.danceId, isAlternate: true);
    }
  }
  return result;
}
