import 'dart:async';

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../../l10n/app_localizations.dart';
import '../data/user_figures_scope.dart';
import '../data/dialect_library_scope.dart';
import '../data/show_custom_figures_scope.dart';
import '../glossary/custom_figures.dart';
import '../glossary/cc_term_import.dart';
import '../glossary/user_figure_import.dart';
import '../theme/app_spacing.dart';
import 'import_cc_terms_screen.dart';
import 'import_user_figures_screen.dart';
import '../data/archive_intake_labels.dart';
import '../data/archive_intake_service.dart'
    show ArchiveIntakeRejectionReason, isBackupContainerJson;
import '../data/callersbox_online.dart';
import '../data/dance_code_scanner.dart';
import '../data/dance_link_intake.dart';
import '../data/dance_organiser_events_worker.dart';
import '../data/chosen_import_file.dart';
import '../data/import_work_runner.dart';
import '../data/dance_reimport.dart';
import '../export/dance_code.dart' show DanceLinkException;
import '../data/import_diagnostic_labels.dart';
import '../data/import_error_labels.dart';
import '../data/import_target_facts.dart';
import '../data/import_io.dart';
import '../editor/pay_currency.dart' show payLocaleTag;
import '../data/online_search.dart';
import '../data/photo_capture.dart';
import '../data/program_ambiguous_review.dart';
import '../data/repositories_scope.dart';
import '../data/active_dialect_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/decimal_turns_scope.dart';
import '../data/shorthand_mappings_controller.dart';
import '../data/shorthand_mappings_scope.dart';
import '../data/show_glossary_scope.dart';
import '../data/sync_writer_lifecycle_scope.dart';
import '../data/default_import_tags.dart';
import '../data/text_recognition.dart';
import '../data/title_list_import.dart';
import '../data/venue_entity_mode_scope.dart';
import '../diagnostics/error_log.dart';
import '../search/facet_labels.dart';
import '../utils/undo_snack_bar.dart';
import '../widgets/confirm_discard_changes.dart';
import '../widgets/figure_diff_view.dart';
import '../widgets/import_photo_text_sheet.dart';
import '../widgets/notice_card.dart';
import 'custom_fields_screen.dart' show showCustomFieldSharingNoticeOnce;
import 'dance_editor_screen.dart';
import 'dance_reimport_flow.dart' show danceReimportNotice;
import 'import_lessons.dart';
import 'import_shorthand_seed_screen.dart';
import 'published_collection_catalog_screen.dart';
import '../published_collections/published_collection_manifest.dart';
import '../published_collections/published_collection_service.dart';
import '../theme/app_motion.dart';
import '../theme/app_shapes.dart';
import 'import_csv_mapping.dart';
import '../theme/destructive_button_style.dart';
import '../theme/state_fills.dart';
import '../widgets/app_dropdown_field.dart';

/// Most characters of a heading that the question about its figures shows
/// ([RepeatedPassage]): enough to know it by.
const int _passageHeadingMax = 60;

/// Soft threshold (issue #432) on the number of entities in a **shared** bundle
/// (dances + choreographers + programs + venues, via
/// [compendiumArchiveEntityCount]). At or below this the review proceeds
/// silently; above it the review screen shows an advisory warning — but the
/// import can still be completed. It is deliberately a soft cap, not a block: a
/// user may legitimately share a large collection, and the real protection is
/// that nothing commits without the review/consent step.
const int kSharedBundleSoftCapEntities = 500;

/// A shared [CompendiumArchive] bundle that has already been decoded and
/// validated Dart-side by `ArchiveIntakeService` (size cap, UTF-8, well-formed
/// archive, schema-forward refusal) and is ready to be reviewed and — only on
/// the user's confirmation — committed through [CompendiumArchiveImporter].
///
/// Handed to [ImportReviewScreen] so the OS share target reuses the exact same
/// review/consent UI as the manual import flows (issue #432): nothing is written
/// until the user confirms on the review screen.
@immutable
class SharedBundleImport {
  const SharedBundleImport({
    required this.json,
    required this.archive,
    required this.entityCount,
  });

  /// The raw, validated archive JSON the dance side is planned from.
  final String json;

  /// The decoded archive; its programs and venues are committed alongside the
  /// dances by [CompendiumArchiveImporter] once the user confirms.
  final CompendiumArchive archive;

  /// Total entities the bundle would write, computed pre-render from the
  /// validated decode. Drives the soft-cap warning (see
  /// [kSharedBundleSoftCapEntities]).
  final int entityCount;
}

/// A verified published archive seeded directly into the review flow. The
/// archive bytes were authenticated by the catalog service; this class only
/// carries the decoded text and manifest-authoritative metadata to planning.
@immutable
class PublishedCollectionSeed {
  const PublishedCollectionSeed({required this.json, required this.metadata});

  final String json;
  final PublishedCollectionMetadata metadata;
}

/// The adapter-agnostic in-app import experience (ROADMAP 6.3): pick or paste a
/// source payload, [ImportPipeline.plan] it non-destructively, review every
/// discovered record (with its parse quality, issues, and dedupe verdict),
/// resolve any ambiguous matches, commit, and offer an undo.
///
/// The screen takes a list of selectable [ImportSource]s so it is not tied to
/// any one source; this wires a pasted list of dance titles ("a list of titles",
/// issue #823), the [CallersBoxAdapter] ("The Caller's Box", the source selected
/// on open), the [ContraDbHtmlAdapter] ("ContraDB"), the generic
/// [GenericJsonAdapter] ("Caller's Compendium JSON"), and the byte-based
/// [CallersCompanionUsrAdapter] ("a Caller's Companion .USR file"). The `.USR`
/// source picks a binary file (bytes, not text) and commits and undoes
/// **programs** alongside dances via [CallersCompanionUsrImporter], as a Dance
/// Organiser database does its events via [DanceOrganiserImporter] (#2807) and
/// a shared bundle its programs via the archive importer; every other source
/// is dance-only. The title-list source is the only one whose
/// payload is typed rather than picked or fetched, and the only one that plans
/// through [resolveTitleList] instead of an adapter — but it still commits
/// through the same review/consent step as everything else, so nothing it
/// resolves is written until the user confirms. The user picks the source
/// explicitly (a dropdown) so a bare id — which has no host to auto-detect —
/// routes unambiguously. A fresh adapter is built per plan because adapters may
/// hold per-discovery state.
class ImportReviewScreen extends StatefulWidget {
  const ImportReviewScreen({
    super.key,
    required this.sources,
    this.picker,
    this.bytePicker,
    this.filePicker,
    this.fetcher,
    this.archiveDecoder,
    this.onlineService,
    this.onClose,
    this.isActive = true,
    this.sharedBundle,
    this.publishedCollection,
    this.publishedCollectionService,
    this.onCommitStateChanged,
    this.programAmbiguousImport,
    this.onProgramCommitted,
  }) : assert(sources.length > 0, 'at least one import source is required'),
       assert(
         programAmbiguousImport == null || onProgramCommitted != null,
         'programAmbiguousImport requires onProgramCommitted — otherwise a '
         'committed candidate can never be linked back into its program slot',
       ),
       assert(
         programAmbiguousImport == null || sharedBundle == null,
         'programAmbiguousImport and sharedBundle are two different seeding '
         'paths and are never combined by any caller',
       ),
       assert(
         publishedCollection == null ||
             (sharedBundle == null && programAmbiguousImport == null),
         'publishedCollection is a standalone verified seed',
       );

  /// The selectable import sources. The screen opens on the one marked
  /// [ImportSource.preselected], falling back to the first when none is —
  /// order and default selection are deliberately separate (issue #823).
  final List<ImportSource> sources;

  /// Test seam for choosing a file as canned text. When null the screen uses
  /// [filePicker], which defaults to [pickImportAnyFile] (native open-file
  /// dialog). A text picker carries no file name, so injecting one skips
  /// extension-based source detection.
  final ImportPicker? picker;

  /// Test seam for choosing a **binary** file (byte sources such as Caller's
  /// Companion `.USR`); overrides the selected [ImportSource.bytePicker] when
  /// provided. Widget tests inject canned bytes so no real picker plugin runs.
  final ImportBytePicker? bytePicker;

  /// Test seam for the name-aware file choice behind "Choose file…". Used when
  /// [picker] is not provided; defaults to [pickImportAnyFile]. The chosen
  /// file's extension selects the import source (see
  /// [importSourceKindForFileName]); [picker] yields text only, so it never
  /// does.
  final ImportFilePicker? filePicker;

  /// Test seam for the archive decode the screen runs once per plan to decide
  /// whether the text is a shared bundle; defaults to [archiveFromJson]. Widget
  /// tests inject a counting wrapper to assert the decode is not repeated per
  /// edit.
  @visibleForTesting
  final ArchiveMapDecoder? archiveDecoder;

  /// Test seam for fetching a URL; defaults to [fetchImportUrl] (real HTTP
  /// GET). Widget tests inject canned text or a throwing fake so no real
  /// network call is made.
  final UrlFetcher? fetcher;

  /// Test seam for the online source a pasted title list is resolved against;
  /// defaults to a real [CallersBoxOnline]. Widget tests inject a fake so no
  /// real search or per-dance fetch is made.
  final OnlineSearchService? onlineService;

  /// Invoked to dismiss the screen when it is **embedded** (e.g. in the
  /// Collection blade's detail pane) rather than pushed as a route.
  ///
  /// When non-null the app bar shows a leading close button, and the
  /// post-commit auto-dismiss calls this instead of [Navigator.pop] — because
  /// an embedded screen has no route of its own to pop (popping would dismiss
  /// the whole shell). When null (the pushed / Settings case) the default back
  /// arrow and [Navigator.pop] behavior is preserved.
  final VoidCallback? onClose;

  /// Whether this screen is the one showing. An embedded review stays mounted
  /// when the user switches to another destination of the app shell; while it
  /// is not active it must not ask to discard on a system back meant for the
  /// destination in front. Always true for a pushed review.
  final bool isActive;

  /// A pre-validated shared bundle to review (issue #432). When non-null the
  /// screen skips the manual input phase: it seeds the bundle, plans it
  /// immediately, and lands the user on the review/consent list. On commit it
  /// routes through [CompendiumArchiveImporter] (dances + programs + venues) and
  /// shows the same result summary, with its Undo, as the manual import flows.
  /// When null the screen behaves exactly as the manual import flows do.
  final SharedBundleImport? sharedBundle;

  /// Notifies an embedding shell while a commit is running so it cannot replace
  /// this screen before the result/undo handoff completes.
  final ValueChanged<bool>? onCommitStateChanged;

  /// A verified signed collection whose archive should open directly in review.
  final PublishedCollectionSeed? publishedCollection;

  /// When supplied, adds a signed published-collection choice to the source
  /// selector without adding it to [sources], so it cannot become the default
  /// manual import source.
  final PublishedCollectionService? publishedCollectionService;

  /// Program-import lines online resolution could not confidently resolve
  /// (issue #943), pre-previewed non-committingly. When non-null the screen
  /// seeds these as review rows — one per candidate, grouped under their
  /// pasted line — skipping the manual input phase entirely (mirrors
  /// [sharedBundle]'s seeding). Never combined with [sharedBundle] by any
  /// caller. Requires [onProgramCommitted].
  final ProgramAmbiguousImport? programAmbiguousImport;

  /// Invoked once, right before the screen dismisses, after a successful
  /// (non-undone) commit of a [programAmbiguousImport] seed. Keys are
  /// [ProgramAmbiguousLine.originalLineIndex]; a line absent from the map had
  /// no candidate committed (every candidate was left at skip, or none
  /// previewed) and stays a note. [session] is the commit itself, so the
  /// program import can undo these dances with the program (programs.md:
  /// "the same Undo safety net as every other import"). Never invoked when
  /// [programAmbiguousImport] is null.
  final void Function(
    Map<int, String> danceIdsByLineIndex,
    ImportSession session,
  )?
  onProgramCommitted;

  @override
  State<ImportReviewScreen> createState() => _ImportReviewScreenState();
}

/// Decodes an already-parsed archive object; [archiveFromJson]'s shape.
typedef ArchiveMapDecoder =
    ArchiveReadResult Function(Map<String, Object?> root);

/// [mapping] is the spreadsheet import's map-columns step (#2329), between
/// [input] and [planning].
enum _Phase { input, mapping, planning, review, committing }

/// The action the user chose (or that was defaulted) for one record.
enum _ActionKind { create, reimport, link, duplicate, skip, variation }

/// One record's mutable review choice. Defaults are set from the verdict:
/// new → create, reimport → skip (keep-local; never a silent overwrite),
/// ambiguous → skip (never a silent create). See [_defaultChoice].
class _RowChoice {
  _RowChoice(this.kind, [this.linkTargetId]);

  _ActionKind kind;

  /// The candidate dance id to link/reimport/variation-link onto.
  String? linkTargetId;

  /// Whether choosing [_ActionKind.variation] should also create a symmetric
  /// `relatedDance` link back to [linkTargetId] (issue #686). Defaults to
  /// `true` to match [DedupeResolution.variation]'s own default, and only
  /// applies when [kind] is [_ActionKind.variation].
  bool linkBack = true;

  /// Whether choosing [_ActionKind.reimport] also takes the incoming title and
  /// author credit ([DedupeVerdict.alsoTitleAndCredit]). Off by default and
  /// never remembered between imports (maintainer decision, 2026-10-30: "Ask
  /// per import"); only applies when [kind] is [_ActionKind.reimport].
  bool alsoTitleAndCredit = false;
}

/// What [CollectionShell] can ask of an import open in its detail pane, before
/// it puts something the user chose there instead.
abstract interface class ImportReviewCommands {
  /// Asks what the import's own Close button asks, when there is something to
  /// lose. Completes true when the import may be closed; closing it is the
  /// caller's to do.
  Future<bool> confirmLeave();
}

class _ImportReviewScreenState extends State<ImportReviewScreen>
    implements ImportReviewCommands {
  late final CompendiumRepositories _repos;
  bool _started = false;

  /// A picker-only sentinel. It is never planned: selecting it reveals the
  /// verified catalog, whose entry selection supplies real metadata and a source.
  static final ImportSource _publishedCatalogSource = ImportSource(
    kind: ImportSourceKind.publishedCollection,
    adapterFactory: () =>
        throw UnsupportedError('catalog option cannot import'),
  );

  /// The currently selected import source. Defaults to the source that marks
  /// itself [ImportSource.preselected], falling back to the first — order and
  /// default selection are deliberately separate (issue #823), so the dropdown
  /// can lead with the title list while the screen opens on The Caller's Box.
  ///
  /// The "at most one preselected" precondition is asserted in [initState]
  /// rather than the constructor, because the check is not a potentially-const
  /// expression and [ImportReviewScreen]'s constructor is `const`.
  late ImportSource _selected = widget.sources.firstWhere(
    (s) => s.preselected,
    orElse: () => widget.sources.first,
  );

  bool _showPublishedCatalog = false;
  PublishedCollectionEntry? _publishedEntry;
  Uint8List? _publishedArchiveBytes;

  List<ImportSource> get _sourcePickerSources => [
    ...widget.sources,
    if (widget.publishedCollectionService != null) _publishedCatalogSource,
  ];

  @override
  void initState() {
    super.initState();
    assert(
      // `preselected` names the one source the screen opens on. Two of them
      // would silently make the choice order-dependent again — the exact
      // coupling `preselected` exists to break (issue #823) — so fail fast
      // rather than let a custom or refactored list decide by position.
      widget.sources.where((s) => s.preselected).length <= 1,
      'at most one import source may be preselected',
    );
  }

  /// Set once the user picks a source from the dropdown themselves. After that
  /// the URL field stops auto-detecting/overriding the source (manual choice
  /// always wins) — so a deliberate selection is never silently reverted while
  /// the user edits a URL.
  bool _sourceManuallySelected = false;

  final TextEditingController _pasteController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  bool _picking = false;
  bool _fetching = false;

  /// Where a dance code is being read from (#2336), while it is.
  _CodeSource? _codeSource;

  /// The bytes of a picked file for a byte source (Caller's Companion `.USR`,
  /// or a spreadsheet), or `null` when none is chosen / the source is
  /// text-based. Byte sources plan/commit from these bytes instead of
  /// [_textPayload] (a spreadsheet through its decoded text).
  Uint8List? _payloadBytes;

  /// The name of the file behind [_payloadBytes] when it was chosen with
  /// **Choose file…** (#3131), for the chosen-file summary; `null` when the
  /// picker gave none (a byte source's own picker) and for a photo's text
  /// ([_photoText]).
  String? _payloadBytesName;

  /// The text last taken from the **From a photo of text…** sheet, and the
  /// bytes it was put in [_payloadBytes] as. Kept when the source changes, so
  /// the caller's corrections are not lost and the sheet reopens with them;
  /// dropped by Clear and by choosing a file instead.
  ({String text, Uint8List bytes})? _photoText;

  /// Whether the payload is [_photoText], so the screen names it a photo's
  /// text rather than a file.
  bool get _payloadIsPhotoText {
    final photo = _photoText;
    return photo != null && identical(photo.bytes, _payloadBytes);
  }

  /// A text file chosen with **Choose file…** (#3131). Its text is planned in
  /// place of [_pasteController]'s, which stays empty and is switched off
  /// while a file is held, so the screen describes the file instead of
  /// showing it in an editable box. Cleared by the summary's Clear, and when
  /// another payload replaces it (a fetched URL, an opened dance link, a
  /// published collection, a byte file).
  ({String? name, String text, int sizeBytes})? _textFile;

  /// How many dances and programs [_textFile] holds, once counted on a worker
  /// ([countChosenImportFile]); `null` before then, or when the file is not
  /// one whose dances can be counted.
  ({int dances, int programs})? _textFileCounts;

  /// Guards a slow count against a newer pick or a Clear.
  int _textFileGeneration = 0;

  /// The text payload a plan reads: the pasted title list for that source,
  /// else the chosen file's text, else the paste box.
  String get _textPayload => _isPastedTextSource
      ? _pasteController.text
      : (_textFile?.text ?? _pasteController.text);

  /// Forgets [_textFile]. Call inside `setState`.
  void _dropTextFile() {
    _textFileGeneration++;
    _textFile = null;
    _textFileCounts = null;
  }

  /// The archive [_plan] read from a Caller's Companion `.USR` (without its
  /// dances, which live on in the batch), kept so [_commit] can build programs
  /// from it. It is what lets [_plan] release [_payloadBytes] once planning
  /// succeeds. Null for every other source, and reset with [_payloadBytes].
  CcUsrArchive? _usrArchive;

  /// A [SharedBundleImport] decoded from the planned text ([_textPayload]: a
  /// chosen file's, else the paste field's) when that text is
  /// a valid [CompendiumArchive] that carries programs, or a standalone dance
  /// plus referenced metadata.
  ///
  /// Computed **once per plan** by [_refreshPickedBundle] — never per edit — so
  /// typing into a large pasted or picked archive does not reparse it. Null
  /// when the text is absent, not an archive, or does not carry a shared-bundle
  /// payload. It is only read after [_plan] (review/commit phases), so it is
  /// always in sync with the text that was planned.
  ///
  /// **Never write directly** outside [_refreshPickedBundle] and the seed paths
  /// that reset it to null.
  SharedBundleImport? _cachedPickedBundle;

  /// The bundle a dance link pasted into this screen carried (issue #2335),
  /// decoded and validated by [_openDanceLink]. It stands in for
  /// [ImportReviewScreen.sharedBundle], which a link pasted here cannot set,
  /// and like it is authoritative only while the planned text ([_textPayload])
  /// is still its JSON.
  SharedBundleImport? _linkBundle;

  /// The shared bundle this screen was seeded with: the share target's, else a
  /// pasted dance link's.
  SharedBundleImport? get _seededBundle => widget.sharedBundle ?? _linkBundle;

  /// The text [_cachedPickedBundle] was computed from (null before the first
  /// plan). Lets a re-plan of unchanged text (e.g. the error screen's back
  /// button, "Try again" or "Try another file", without an edit) skip the
  /// decode.
  String? _bundleMemoText;

  /// Returns [_cachedPickedBundle]: non-null only when the planned text is a
  /// valid [CompendiumArchive] with programs, or standalone dances plus
  /// metadata.
  ///
  /// Manual-picker shared-bundle sites route through this accessor so they
  /// cannot diverge from each other.
  SharedBundleImport? get _effectivePickedBundle => _cachedPickedBundle;

  bool get _isPublishedImport =>
      _publishedEntry != null || widget.publishedCollection != null;

  bool get _isStandalonePublishedSeed => widget.publishedCollection != null;

  /// The shared-bundle archive represented by the current planned text
  /// ([_textPayload]).
  ///
  /// The immutable [widget.sharedBundle] is authoritative only while the text is
  /// still the JSON seeded by the share target. After "Try another" returns the
  /// user to the editable input and they change the text, routing must follow
  /// the decode [_plan] made for that text instead of silently committing the
  /// original shared bundle (issue #880).
  SharedBundleImport? get _effectiveSharedBundle {
    // A byte source plans its own bytes; the text box may still hold a bundle
    // an earlier import left there.
    if (_isPublishedImport || _isByteSource) return null;
    final sharedBundle = _seededBundle;
    if (sharedBundle != null && _textPayload == sharedBundle.json) {
      return sharedBundle;
    }
    return _effectivePickedBundle;
  }

  /// Re-derives [_cachedPickedBundle] for [text] at plan time.
  ///
  /// Routing follows the decoded JSON: the text is parsed once and is a bundle
  /// candidate only if its root object has a `dances` key — so a key written
  /// with Unicode escapes (`"\u0064ances"`) routes exactly like the literal,
  /// and title lists / unrelated JSON never reach [archiveFromJson]. A
  /// metadata-free dance archive remains on the legacy dance adapter path for
  /// compatibility. A parse error leaves the bundle null; the adapter reports
  /// it at plan time.
  void _refreshPickedBundle(String text) {
    if (text == _bundleMemoText) return;
    _bundleMemoText = text;
    SharedBundleImport? bundle;
    try {
      final root = jsonDecode(text);
      if (root is Map && root.containsKey('dances')) {
        final result = (widget.archiveDecoder ?? archiveFromJson)(
          root.cast<String, Object?>(),
        );
        final hasRootError = result.errors.any(
          (e) => e.entityType == 'archive' && e.kind == ArchiveErrorKind.read,
        );
        final archive = result.archive;
        final hasMetadata =
            archive.tags.isNotEmpty ||
            archive.publishedSources.isNotEmpty ||
            archive.customFields.isNotEmpty ||
            archive.difficultyLevels.isNotEmpty ||
            archive.userFigures.isNotEmpty;
        if (!hasRootError &&
            (archive.programs.isNotEmpty ||
                (archive.dances.isNotEmpty && hasMetadata))) {
          bundle = SharedBundleImport(
            json: text,
            archive: archive,
            entityCount: compendiumArchiveEntityCount(archive),
          );
        }
      }
    } catch (_) {
      // diagnostics: silent — not a decodable archive; leave bundle null,
      // the dance-only path handles it unchanged and GenericJsonAdapter will
      // report the error at plan time (which is logged there instead).
    }
    _cachedPickedBundle = bundle;
  }

  /// True when the selected source imports from a picked binary file rather than
  /// pasted/fetched text (governs the input UI and which plan path runs).
  bool get _isByteSource => _selected.bytePicker != null;

  /// Whether the source is planned as a spreadsheet, through the map-columns
  /// step: a CSV (#2329), or a text or Markdown file read into the same
  /// columns (#2330).
  bool get _isSpreadsheetSource =>
      _selected.kind == ImportSourceKind.csv ||
      _selected.kind == ImportSourceKind.textDocument;

  /// True when the selected source's payload is typed by the user rather than
  /// picked or fetched (the pasted title list, issue #823). Governs the input
  /// affordances and routes planning through [resolveTitleList] instead of an
  /// adapter.
  bool get _isPastedTextSource => _selected.pastedTextOnly;

  /// The resolved pasted title list awaiting review, or `null` for every other
  /// source. Carries the rows for titles that produced nothing importable, which
  /// have no place in [_batch] but must still be shown (issue #823).
  ///
  /// Changed **only** in lockstep with [_batch] — set by [_adoptBatch], cleared
  /// by [_resetToInput] — so it never describes a batch other than the one under
  /// review. Assigning it anywhere else reintroduces the leak raised in review of
  /// PR #842, where a resolution outlived its plan and another source's review
  /// rendered this one's already-owned / not-found groups and summary counts.
  TitleListResolution? _titleList;

  /// Row index → [ProgramAmbiguousLine.originalLineIndex], for a row seeded
  /// from [ImportReviewScreen.programAmbiguousImport]; empty list otherwise.
  /// Parallel to `_batch.records` — index `i` here describes `_batch!.records[i]`.
  /// Rows sharing the same line index are the candidates for one pasted
  /// program line, in the order [buildProgramAmbiguousImport] previewed them.
  List<int?> _programLineOfRow = const [];

  /// Generic ambiguity group id for each flattened batch row.
  List<String?> _ambiguousGroupOfRow = const [];
  AmbiguousReviewImport? _ambiguousReview;

  /// Progress through the title-list online lookups as `(done, total)`, or
  /// `null` when no title-list resolution is running.
  (int, int)? _titleListProgress;

  /// How many records the running commit has handled, as `(done, total)`, or
  /// `null` when none is running, the commit reports no progress (the Edit
  /// single-dance commit, the shared-bundle commit) or it has no dances to
  /// count ([_onCommitProgress]).
  (int, int)? _commitProgress;

  /// How far through parsing the file/paste [_plan] is, 0–1, or `null` before
  /// the first report (an indeterminate spinner). A large `.USR` takes tens of
  /// seconds to parse; a spinner that never moves reads as a hang.
  double? _planProgress;

  /// Set when the user cancels an in-flight title-list resolution; read by the
  /// resolver between titles so the run stops without issuing further requests.
  /// Nothing is ever written during resolution, so a cancel simply discards the
  /// partial work.
  bool _titleListCancelled = false;

  /// User-presentable message from the last refused paste into the title-list
  /// field (a hard cap tripped, a dance link that could not be read, or a full
  /// backup), or `null`.
  String? _titleListError;

  /// The source URL the current payload was fetched from, stashed on
  /// [ImportRequest.uri] for provenance. Cleared whenever the payload is
  /// replaced by a file pick or a manual paste edit so it never goes stale;
  /// file/paste imports leave `uri == null`.
  String? _sourceUri;

  /// User-presentable message from the last failed URL fetch, or `null`.
  String? _fetchError;

  /// User-presentable refusal of the text in the paste field (a full backup
  /// pasted there), shown under the field until the text is edited or
  /// replaced, or `null`.
  String? _pasteError;

  /// Whether the text payload came from a file (a pick, or a file shared into
  /// the app) rather than a paste or a URL fetch. Set by [_chooseFile] and the
  /// share-target seed; cleared by a successful fetch, by any hand edit of
  /// the paste field and by the chosen file's Clear. It only chooses the back-to-input label in
  /// [_tryAgainLabel], so it is never persisted.
  bool _payloadFromFile = false;

  _Phase _phase = _Phase.input;

  /// A spreadsheet import's decoded text, once its file has been read
  /// ([decodeCsvBytes]); the map-columns step reads it.
  String? _csvText;

  /// A text or Markdown file's decoded text (#2330), kept so the map-labels
  /// step can read it again from another starting point.
  String? _textSource;

  /// Where each dance in [_textSource] starts ([readTextDocument]'s
  /// `danceLevel`), and the choices the file offers.
  int _textLevel = 0;
  List<int> _textLevels = const [];

  /// The caller's custom fields, offered as targets on the map-columns step.
  List<CustomFieldDef> _csvFields = const [];

  /// The caller's configured difficulty levels, for a Level column.
  List<DifficultyLevel> _csvLevels = const [];

  /// The column mapping the caller confirmed. Planning and committing a
  /// spreadsheet use it; going back to the input step clears it.
  CsvImportMapping? _csvMapping;

  ImportBatchResult? _batch;
  List<_RowChoice> _choices = const [];

  /// The filter facts of each row of a Dance Organiser batch (#2806), or
  /// nulls for any other source. Set with [_choices].
  List<DanceOrganiserRowFacts?> _doFacts = const [];

  /// The Dance Organiser review's filters (maintainer decision 1 on #2806).
  bool _doHasInstructions = false;
  String? _doFormat;
  String? _doStyle;
  final TextEditingController _doMinCalled = TextEditingController();

  /// Indices of review rows already committed on their own via the per-row
  /// **Edit** action. These are excluded from the batch [_commit] (so they are
  /// never imported twice) and render as "Imported" instead of offering actions.
  final Set<int> _committed = <int>{};

  /// The rows **Review selected** narrowed the list to (#3131): those set to
  /// be imported when it was chosen, or `null` while every row shows. Held as
  /// chosen rather than worked out live, so a row changed while narrowed
  /// stays in view and can be changed back. Cleared with the batch.
  Set<int>? _reviewSelectedRows;

  /// Review selected and Show all replace each other, so keyboard focus is
  /// handed from one to the other instead of being lost with the button
  /// that was pressed.
  final FocusNode _reviewSelectedFocus = FocusNode();
  final FocusNode _showAllFocus = FocusNode();

  /// Narrows or widens the list ([narrowTo] null shows every row), and
  /// moves focus to the button that takes the pressed one's place, if the
  /// pressed one had it.
  void _setReviewSelected(Set<int>? narrowTo) {
    final from = narrowTo == null ? _showAllFocus : _reviewSelectedFocus;
    final to = narrowTo == null ? _reviewSelectedFocus : _showAllFocus;
    final hadFocus = from.hasFocus;
    setState(() => _reviewSelectedRows = narrowTo);
    if (!hadFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && to.context != null) to.requestFocus();
    });
  }

  /// Caller's Companion `zk_Dance_ID` → dance id, for each `.USR` dance the
  /// per-row **Edit** action committed. Handed to the batch [_commit] so the
  /// file's sets and related dances still name those dances instead of
  /// recording them as not imported.
  final Map<String, String> _editCommittedCcDanceIds = <String, String>{};

  /// Dances a Dance Organiser review's **Import and edit** wrote, by their
  /// Dance Organiser identity, so the batch Import links event slots to them
  /// (#2807).
  final Map<DanceOrganiserDanceKey, String> _editCommittedDoDanceIds = {};

  /// The Dance Organiser file the review was planned from: its events become
  /// programs at commit (#2807). Null for any other source.
  DanceOrganiserDatabase? _doDatabase;

  /// Whether a Dance Organiser commit brings the file's events across.
  bool _doImportEvents = true;

  /// What the file's events will become, worked out at plan time for the
  /// review's events card (#2807).
  _DanceOrganiserEventsPreview? _doEventsPreview;

  /// The keys of [_editCommittedCcDanceIds] whose dance the per-row **Edit**
  /// re-imported. The batch [_commit] adds none of the file's related-dance
  /// links to those, as it adds none to a dance it re-imports itself
  /// (INTAKE-7).
  final Set<String> _editReimportedCcDanceIds = <String>{};

  /// Existing dance id → title, for showing candidate/reimport target names.
  Map<String, String> _titlesById = const {};

  /// Row index → confident candidate's dance id → the figure-level diff
  /// (issue #686) between that candidate ([DedupeCandidate.confident]) and
  /// the previewed draft, computed once per plan in [_adoptBatch]. Every
  /// confident candidate has its own entry (#3119 F26): several editions of
  /// one dance can each be confident, and each must be compared as itself, so
  /// the comparison shown is always the one for the target the row chose. A
  /// candidate with no entry (no confident match, or its dance vanished out
  /// from under the review) falls back to the pre-#686 plain link option,
  /// conservatively, rather than being guessed at.
  Map<int, Map<String, FigureDiffResult>> _confidentDiffs = const {};

  /// Row → which of its draft's [StructuredDraft.repeatedPassages] the user
  /// left out of the count (ADR-014 §7). A row with no entry counts them all.
  Map<int, Set<int>> _leftOutPassages = const {};

  /// Row [i]'s draft as Import would write it.
  StructuredDraft _draftOf(int i) {
    final draft = _batch!.records[i].draft;
    final leftOut = _leftOutPassages[i];
    return leftOut == null ? draft : draft.leavingOut(leftOut);
  }

  /// Leaves [passage] of row [i]'s dance out of the count, or counts it again,
  /// and compares the dance anew with the ones it may be a version of.
  Future<void> _setPassageLeftOut(int i, int passage, bool leftOut) async {
    final batch = _batch!;
    final passages = {...?_leftOutPassages[i]};
    leftOut ? passages.add(passage) : passages.remove(passage);
    setState(() => _leftOutPassages = {..._leftOutPassages, i: passages});
    if (!_confidentDiffs.containsKey(i)) return;
    Map<String, FigureDiffResult>? diffs;
    try {
      diffs = (await _computeConfidentDiffs(
        ImportBatchResult(
          records: [
            ImportRecordPlan(
              draft: _draftOf(i),
              verdict: batch.records[i].verdict,
            ),
          ],
        ),
      ))[0];
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'import_review_screen.passage_comparison',
      );
    }
    if (!mounted ||
        !identical(batch, _batch) ||
        !identical(passages, _leftOutPassages[i])) {
      return;
    }
    // Without a comparison, none is shown, rather than the one from before.
    setState(
      () => _confidentDiffs = {..._confidentDiffs, i: diffs ?? const {}},
    );
  }

  /// Dance id → what tells that dance apart from another the same row offers
  /// under the same title (#3119 F26): its credit, figure count and source.
  /// Loaded in [_adoptBatch] only for targets whose title another target in
  /// their row shares; every other target has no entry and its option shows
  /// the title alone, as before.
  Map<String, ImportTargetFacts> _targetFacts = const {};

  /// Row index → how re-importing that row onto its matched dance changes the
  /// dance's form ([reimportFormChange]), computed once per plan in
  /// [_adoptBatch] for every re-import row whose target could be loaded, and
  /// read again after Import and edit ([_refreshReimportFormChanges]). Only
  /// rows whose re-import changes the form have an entry: the row names what
  /// the change removes, and the warning above Import counts those that
  /// remove something (the maintainer's ruling, 2026-11-28).
  Map<int, ReimportFormChange> _reimportFormChanges = const {};

  Object? _planError;

  Future<PublishedCollectionStatus> _publishedCollectionStatus(
    String collectionId,
    String version,
  ) async {
    final events = await (_publishedImportEvents ??= _repos.collectionImports
        .listAll());
    final heldCounts = await (_publishedHeldCounts ??= _repos.collectionImports
        .heldCounts(
          events.map((event) => (event.collectionId, event.version)),
        ));
    final matching = events
        .where((event) => event.collectionId == collectionId)
        .map((event) => event.version)
        .toList();
    return PublishedCollectionStatus(
      heldCount: heldCounts[(collectionId, version)] ?? 0,
      importedVersion: matching.isEmpty
          ? null
          : matching.reduce(
              (a, b) => comparePublishedCollectionVersions(a, b) >= 0 ? a : b,
            ),
    );
  }

  Future<bool> _isOlderThanImported(String id, String version) async {
    final status = await _publishedCollectionStatus(id, version);
    return isOlderThanImportedPublishedVersion(version, status.importedVersion);
  }

  Future<List<CollectionImportEvent>>? _publishedImportEvents;
  Future<Map<(String, String), int>>? _publishedHeldCounts;

  Future<void> _selectPublishedCollection(
    PublishedCollectionEntry entry,
    List<int> archiveBytes,
  ) async {
    final service = widget.publishedCollectionService;
    if (service == null) {
      throw StateError(
        'Published collection service is required for catalog imports',
      );
    }
    service.verifyArchiveBytes(entry, archiveBytes);
    // Refuse to roll a newer imported collection back (SUPPLY-2). The catalog
    // already disables such entries; this covers any other route here.
    var older = false;
    try {
      older = await _isOlderThanImported(entry.id, entry.version);
    } catch (error, stackTrace) {
      // Fail open, as in _planPublishedSeed: an unreadable local status must
      // not turn into an unhandled error that blocks the import.
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'import_review_screen._selectPublishedCollection',
      );
    }
    if (older || !mounted) return;
    final metadata = PublishedCollectionMetadata(
      collectionId: entry.id,
      collectionVersion: entry.version,
      archiveDigest: entry.sha256,
      permission: entry.permission.declaration,
      license: entry.license,
    );
    final seed = PublishedCollectionSeed(
      json: utf8.decode(archiveBytes),
      metadata: metadata,
    );
    final source = ImportSource(
      kind: ImportSourceKind.publishedCollection,
      adapterFactory: () => PublishedCollectionAdapter(seed.metadata),
      preselected: true,
    );
    setState(() {
      _showPublishedCatalog = false;
      _publishedEntry = entry;
      _publishedArchiveBytes = Uint8List.fromList(archiveBytes);
      _selected = source;
      _sourceManuallySelected = true;
      _payloadBytes = null;
      _usrArchive = null;
      _sourceUri = null;
      _fetchError = null;
      _titleListError = null;
      _cachedPickedBundle = null;
      _bundleMemoText = null;
      _dropTextFile();
      _pasteController.text = seed.json;
    });
    await _plan();
  }

  /// Plans a standalone verified seed unless it is older than the imported
  /// version of the same collection (SUPPLY-2), in which case the review shows
  /// its generic "could not read" state and nothing is planned or written.
  Future<void> _planPublishedSeed(PublishedCollectionSeed seed) async {
    final metadata = seed.metadata;
    var older = false;
    try {
      older = await _isOlderThanImported(
        metadata.collectionId,
        metadata.collectionVersion,
      );
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'import_review_screen._planPublishedSeed',
      );
      // The local lookup failing must not strand the screen; planning carries
      // on as it did before this guard existed.
    }
    if (older) {
      if (!mounted) return;
      setState(() {
        _planError = StateError('older than imported published collection');
        _phase = _Phase.review;
      });
      return;
    }
    await _plan();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _repos = RepositoriesScope.of(context);
      final bundle = widget.sharedBundle;
      final published = widget.publishedCollection;
      if (published != null) {
        _pasteController.text = published.json;
        _sourceUri = null;
        _planPublishedSeed(published);
      } else if (bundle != null) {
        // Share-target intake (issue #432): the bundle was already decoded and
        // validated Dart-side. Seed it and plan immediately so the user lands
        // on the review/consent list — skipping the manual input phase — with
        // nothing written until they confirm.
        //
        // _cachedPickedBundle stays null, which is correct: while the text is
        // unchanged, _effectiveSharedBundle returns widget.sharedBundle without
        // consulting the cache. If the user edits after "Try another", the next
        // _plan decodes the new text and _effectiveSharedBundle follows it.
        _pasteController.text = bundle.json;
        _sourceUri = null;
        _payloadFromFile = true;
        _plan();
      } else if (widget.programAmbiguousImport != null) {
        // Program-import fallback ambiguity (issue #943): skip the manual
        // input phase entirely, mirroring the sharedBundle seeding above —
        // there is no adapter to run, only already-previewed candidates to
        // lay out for review.
        _adoptProgramAmbiguousSeed(widget.programAmbiguousImport!);
      }
    }
  }

  @override
  void dispose() {
    _pasteController.dispose();
    _urlController.dispose();
    _reviewSelectedFocus.dispose();
    _showAllFocus.dispose();
    _doMinCalled.dispose();
    super.dispose();
  }

  /// The refusal for a full backup brought to this screen: the message an
  /// opened backup gets from the operating-system intake (PLAT-2).
  static String _backupMessage(AppLocalizations l10n) =>
      archiveIntakeRejectionMessage(l10n, ArchiveIntakeRejectionReason.backup);

  Future<void> _chooseFile() async {
    final textPicker = widget.picker;
    final filePicker = widget.filePicker ?? pickImportAnyFile;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _picking = true);
    try {
      final String text;
      String? fileName;
      int? fileBytes;
      ImportSource? detected;
      Uint8List? usrBytes;
      if (textPicker != null) {
        final picked = await textPicker();
        if (!mounted || picked == null) return;
        text = picked;
      } else {
        final picked = await filePicker();
        if (!mounted || picked == null) return;
        fileName = picked.name;
        fileBytes = picked.bytes.length;
        // The extension names the source: a `.ccshare` is never a Caller's Box
        // payload and a `.usr` is never text, so switch rather than make the
        // user do it before the import can work.
        final kind = importSourceKindForFileName(picked.name);
        for (final s in widget.sources) {
          if (s.kind == kind) detected = s;
        }
        if (detected?.bytePicker != null) {
          usrBytes = picked.bytes;
          text = '';
        } else {
          text = utf8.decode(picked.bytes);
        }
      }
      // A full backup is Restore's to read, not an import's (PLAT-2). Opened
      // from the operating system it is refused with this message by
      // ArchiveIntakeService; chosen here it would otherwise reach the review
      // and read "No dances found". Nothing is put up for review, and the
      // source and input are left as they were.
      if (isBackupContainerJson(text)) {
        messenger.showSnackBar(
          SnackBar(
            key: const ValueKey('import-file-is-backup'),
            content: Text(_backupMessage(l10n)),
          ),
        );
        return;
      }
      if (detected != null && detected != _selected) {
        _switchSourceForPickedFile(detected);
      }
      if (usrBytes != null) {
        setState(() {
          _photoText = null;
          _payloadBytes = usrBytes;
          _payloadBytesName = fileName;
          _usrArchive = null;
          // A new file is mapped afresh (#2329).
          _csvMapping = null;
          _csvText = null;
          _textSource = null;
          _dropTextFile();
        });
        return;
      }
      // The file is described, not poured into the editable paste box
      // (#3131): its text is held apart and planned as it is, and the box is
      // emptied and switched off while the file is held.
      final generation = ++_textFileGeneration;
      setState(() {
        _photoText = null;
        _pasteController.clear();
        _textFile = (
          name: fileName,
          text: text,
          // The picked bytes' length; only the text-only test seam has no
          // bytes, and encodes its text to measure it.
          sizeBytes: fileBytes ?? utf8.encode(text).length,
        );
        _textFileCounts = null;
        _pasteError = null;
        // A freshly picked file replaces any URL-sourced payload; drop stale
        // provenance so this import is recorded as file/paste (uri == null).
        // The shared-bundle decision is made once, later, by _plan.
        _sourceUri = null;
        _payloadFromFile = true;
      });
      unawaited(_countTextFile(text, generation));
    } on ImportFileIsBackupException {
      // diagnostics: silent — a backup refused as an import, with the backup message above; expected, not an error.
      // A full backup the reader refuses ([readImportAnyFileBytes]): one
      // saved with a .csv, .txt or .md name at any size, or one over the import
      // cap but within a backup's: given the backup message, as a backup with
      // any other name is, rather than read as a file or called too large.
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('import-file-is-backup'),
          content: Text(_backupMessage(l10n)),
        ),
      );
    } on ImportFileTooLargeException catch (e, stackTrace) {
      // Untrusted input rejected before it was read into memory — tell the user
      // plainly (accessible SnackBar) and leave the input untouched.
      logCaughtError(e, stackTrace, source: 'import_review_screen._chooseFile');
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('import-file-too-large'),
          content: Text(importFileTooLargeMessage(l10n, e)),
        ),
      );
    } on FormatException catch (e, stackTrace) {
      // Not UTF-8 text (FAIL-4): saved in another encoding, or not text at
      // all. Said plainly, as the restore picker does, instead of a tap that
      // visibly did nothing.
      logCaughtError(e, stackTrace, source: 'import_review_screen._chooseFile');
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('import-file-not-text'),
          content: Text(l10n.importFileNotText),
        ),
      );
    } on Object catch (e, stackTrace) {
      // Locked by another app, on a drive that went away, or refused by the
      // file system (FAIL-4).
      logCaughtError(e, stackTrace, source: 'import_review_screen._chooseFile');
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('import-file-unreadable'),
          content: Text(l10n.importFileUnreadable),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Counts the dances in a chosen text file on a worker, for its summary
  /// (#3131). A newer pick or a Clear in the meantime wins.
  Future<void> _countTextFile(String text, int generation) async {
    ({int dances, int programs})? counts;
    try {
      counts = await countChosenImportFileOnWorker(text);
    } on Object catch (e, stackTrace) {
      // Only the shape: the file is the user's own content (issue #963).
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._countTextFile',
      );
      return;
    }
    if (!mounted || generation != _textFileGeneration) return;
    setState(() => _textFileCounts = counts);
  }

  /// Moves the selection to [source] because the picked file's extension
  /// identifies it. Resets what belonged to the previous source exactly as the
  /// dropdown does, but leaves [_sourceManuallySelected] alone: this is not a
  /// deliberate dropdown choice, so it must not switch URL auto-detection off.
  void _switchSourceForPickedFile(ImportSource source) {
    setState(() {
      _showPublishedCatalog = false;
      _publishedEntry = null;
      _publishedArchiveBytes = null;
      _selected = source;
      _fetchError = null;
      _pasteError = null;
      _sourceUri = null;
      _payloadBytes = null;
      _usrArchive = null;
      _titleListError = null;
    });
  }

  /// The source a photo's text is read by, the text file one, or null when
  /// this screen does not offer it.
  ImportSource? get _photoTextSource {
    for (final source in widget.sources) {
      if (source.kind == ImportSourceKind.textDocument) return source;
    }
    return null;
  }

  /// **From a photo of text…**: takes the text of a photo, corrected by
  /// the user, from [ImportPhotoTextSheet] and reads it as a chosen text file
  /// is read (#2330), so it goes through the same label mapping, review and
  /// commit. Opened again while that text is kept ([_photoText]), the sheet
  /// starts from it. Closing the sheet leaves the screen as it was.
  Future<void> _importPhotoText(ImportSource source) async {
    final text = await ImportPhotoTextSheet.show(
      context,
      initialText: _photoText?.text ?? '',
    );
    if (!mounted || text == null) return;
    if (source != _selected) _switchSourceForPickedFile(source);
    final bytes = utf8.encode(text);
    setState(() {
      _photoText = (text: text, bytes: bytes);
      _payloadBytes = bytes;
      _payloadBytesName = null;
      _usrArchive = null;
      _csvMapping = null;
      _csvText = null;
      _textSource = null;
      _dropTextFile();
    });
    await _plan();
  }

  /// Picks the raw bytes of a file for a byte source (Caller's Companion
  /// `.USR`, or a spreadsheet). Uses the screen-level [ImportReviewScreen.bytePicker]
  /// test seam when provided, else the selected source's own
  /// [ImportSource.bytePicker].
  Future<void> _chooseUsrFile() async {
    final picker = widget.bytePicker ?? _selected.bytePicker;
    if (picker == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _picking = true);
    try {
      final bytes = await picker();
      if (!mounted || bytes == null) return;
      setState(() {
        _photoText = null;
        _payloadBytes = bytes;
        _payloadBytesName = null;
        _usrArchive = null;
        // A new file is mapped afresh (#2329).
        _csvMapping = null;
        _csvText = null;
        _textSource = null;
      });
    } on ImportFileTooLargeException catch (e, stackTrace) {
      logCaughtError(
        e,
        stackTrace,
        source: 'import_review_screen._chooseUsrFile',
      );
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('import-file-too-large'),
          content: Text(importFileTooLargeMessage(l10n, e)),
        ),
      );
    } on ImportFileIsBackupException {
      // diagnostics: silent — a backup renamed .csv or .txt, refused with the backup message; expected, not an error
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('import-file-is-backup'),
          content: Text(_backupMessage(l10n)),
        ),
      );
    } on Object catch (e, stackTrace) {
      // The bytes are read as they are, so only the file system can fail
      // here (FAIL-4).
      logCaughtError(
        e,
        stackTrace,
        source: 'import_review_screen._chooseUsrFile',
      );
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('import-file-unreadable'),
          content: Text(l10n.importFileUnreadable),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  /// Reads a dance link (issue #2335) pasted into the link or text field and,
  /// when it holds a dance, seeds its bundle and plans it: the same review an
  /// opened share file gets, so nothing is written until the user commits.
  /// The link is untrusted ([validateDanceLink] caps and validates it); one
  /// that cannot be read leaves the input as it was and says why. No network.
  Future<void> _openDanceLink(String link) async {
    final l10n = AppLocalizations.of(context);
    String? refusal;
    SharedBundleImport? bundle;
    try {
      final validation = await validateDanceLink(link);
      if (validation.isRejected) {
        refusal = danceLinkIntakeRejectionMessage(l10n, validation.reason!);
      } else {
        bundle = SharedBundleImport(
          json: validation.json!,
          archive: validation.archive!,
          entityCount: validation.entityCount,
        );
      }
    } on DanceLinkException catch (e, stackTrace) {
      // Log-safe: the exception carries only its typed failure, never the link.
      logCaughtError(
        e,
        stackTrace,
        source: 'import_review_screen._openDanceLink',
      );
      refusal = danceLinkRefusalMessage(l10n, e.failure);
    }
    if (!mounted) return;
    if (bundle == null) {
      setState(() {
        _phase = _Phase.input;
        if (_isPastedTextSource) {
          _titleListError = refusal;
        } else {
          _fetchError = refusal;
        }
      });
      return;
    }
    // A dance link is a share file in another form: it goes to the source a
    // picked `.ccshare` goes to.
    ImportSource? shareSource;
    for (final source in widget.sources) {
      if (source.kind == ImportSourceKind.genericJson) shareSource = source;
    }
    if (shareSource != null && shareSource != _selected) {
      _switchSourceForPickedFile(shareSource);
    }
    final seeded = bundle;
    setState(() {
      _linkBundle = seeded;
      _cachedPickedBundle = null;
      _bundleMemoText = null;
      _dropTextFile();
      _pasteController.text = seeded.json;
      _pasteError = null;
      _urlController.clear();
      _sourceUri = null;
      _payloadFromFile = true;
      _fetchError = null;
      _titleListError = null;
    });
    await _plan();
  }

  /// **Scan a dance code** and **Dance code from a picture…** (#2336): takes
  /// a photo with the shared camera service, or reads a chosen picture, finds
  /// the QR code in it, and hands the code's text to [_openDanceLink], the
  /// path a pasted dance link takes, so a scanned code and a pasted link open
  /// the same review. The camera service deletes its photo file, and the
  /// picker the copy it made, before the bytes reach here; the bytes are
  /// dropped once searched. A cancel leaves the screen as it was.
  Future<void> _readDanceCode(_CodeSource source) async {
    final l10n = AppLocalizations.of(context);
    final decoder = DanceCodeDecoderScope.of(context);
    final camera = PhotoCaptureScope.of(context);
    final pickPicture = DanceCodeDecoderScope.pickerOf(context);
    setState(() {
      _codeSource = source;
      _fetchError = null;
    });
    String? text;
    String? refusal;
    try {
      if (source == _CodeSource.camera) {
        text = await scanDanceCode(camera: camera!, decoder: decoder);
      } else {
        final picture = await pickPicture();
        if (picture != null) text = await decoder.decode(picture);
      }
    } on PhotoCaptureException catch (e) {
      // diagnostics: silent — camera access that is off, or an oversized photo; both are shown inline
      refusal = switch (e.reason) {
        PhotoCaptureFailure.accessDenied => l10n.importScanCameraOff,
        PhotoCaptureFailure.noCamera => l10n.importScanNoCamera,
        PhotoCaptureFailure.tooLarge => l10n.importScanTooLarge(
          kDanceCodePhotoMaxBytes ~/ (1024 * 1024),
        ),
      };
    } on DanceCodePictureTooLarge {
      // diagnostics: silent — an oversized picture, refused unread and shown inline
      refusal = l10n.importScanTooLarge(
        kDanceCodePhotoMaxBytes ~/ (1024 * 1024),
      );
    } on DanceCodeScanException catch (e) {
      // diagnostics: silent — the picture held no readable code; the message says which
      refusal = switch (e.failure) {
        DanceCodeScanFailure.noCode => l10n.importScanNoCode,
        DanceCodeScanFailure.damagedCode => l10n.danceLinkRefusedDamaged,
        DanceCodeScanFailure.unreadablePicture => l10n.importScanUnreadable,
      };
    } catch (e, stackTrace) {
      // The camera's, the picker's or the decoder's own failure: not known
      // log-safe, so only its shape is recorded.
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._readDanceCode',
      );
      refusal = l10n.importScanUnreadable;
    }
    if (!mounted) return;
    setState(() => _codeSource = null);
    if (refusal != null) {
      setState(() => _fetchError = refusal);
      return;
    }
    if (text == null) return;
    // Any QR code can be read; only a dance link is opened, never fetched.
    if (!looksLikeDanceLink(text)) {
      setState(() => _fetchError = l10n.danceLinkRefusedNotADance);
      return;
    }
    await _openDanceLink(text);
  }

  Future<void> _fetchFromUrl() async {
    final fetcher = widget.fetcher ?? fetchImportUrl;
    final l10n = AppLocalizations.of(context);
    final input = _urlController.text.trim();
    // A dance link is read here, never fetched (issue #2335).
    if (looksLikeDanceLink(input)) return _openDanceLink(input);
    // The source this request is for; the failure is worded for it. (The
    // dropdown is disabled while fetching, so this is request-local by intent
    // rather than because the selection can change mid-flight.)
    final kind = _selected.kind;
    // Rewrite the typed input into the URL actually fetched (e.g. build the
    // Caller's Box &format=JSON endpoint). A null builder fetches as typed.
    final String target;
    try {
      target = _selected.urlBuilder?.call(input) ?? input;
    } on UrlFetchException catch (e, stackTrace) {
      logCaughtError(
        e,
        stackTrace,
        source: 'import_review_screen._fetchFromUrl.buildUrl',
      );
      setState(() => _fetchError = importErrorMessage(l10n, e));
      return;
    }
    setState(() {
      _fetching = true;
      _fetchError = null;
    });
    try {
      final body = await fetcher(target);
      if (!mounted) return;
      // A fetched backup is refused as a chosen one is: said under the URL,
      // with the text field left as it was, so there is nothing to review.
      if (isBackupContainerJson(body)) {
        setState(() => _fetchError = _backupMessage(l10n));
        return;
      }
      setState(() {
        // A fetched payload replaces a chosen file (#3131).
        _dropTextFile();
        _pasteController.text = body;
        _pasteError = null;
        // Provenance is the URL actually fetched (the resolved endpoint), not
        // the human URL/id the user typed.
        _sourceUri = target;
        _payloadFromFile = false;
      });
    } on UrlFetchException catch (e, stackTrace) {
      if (!mounted) return;
      // A backup refused as a backup is an expected outcome, not an error: it
      // is said under the URL field and is not logged. Every other fetch
      // failure is logged, as before.
      if (e.reason != UrlFetchFailureReason.backupFile) {
        logCaughtError(
          e,
          stackTrace,
          source: 'import_review_screen._fetchFromUrl.fetch',
        );
      }
      setState(
        () => _fetchError = importErrorMessage(
          l10n,
          attributeFetchFailure(e, kind),
        ),
      );
    } catch (e, stackTrace) {
      if (!mounted) return;
      // Never surface the raw error to the user (CWE-209); keep it for debug
      // logging only and show a generic, localized fetch-failure message.
      if (kDebugMode) {
        debugPrint('Import URL fetch failed: $e');
      }
      // Same CWE-209 caution as the debug-only print above: an arbitrary
      // fetch-transport error is not known log-safe, so only its shape is
      // recorded (issue #963).
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._fetchFromUrl.fetch',
      );
      setState(
        () => _fetchError = importErrorMessage(
          l10n,
          attributeFetchFailure(
            const UrlFetchException(UrlFetchFailureReason.unreachable),
            kind,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _plan() async {
    final publishedEntry = _publishedEntry;
    final publishedBytes = _publishedArchiveBytes;
    if (publishedEntry != null && publishedBytes != null) {
      widget.publishedCollectionService!.verifyArchiveBytes(
        publishedEntry,
        publishedBytes,
      );
    }
    final payload = publishedBytes == null
        ? _textPayload
        : utf8.decode(publishedBytes);
    final bytes = _payloadBytes;
    if (_isByteSource) {
      if (bytes == null) return;
    } else if (payload.trim().isEmpty) {
      return;
    }
    // A full backup pasted into the text field is Restore's to read (PLAT-2),
    // as one chosen with Choose file… is: said under the field it was pasted
    // in, and nothing is planned. [isBackupContainerJson] scans the text once
    // and parses it only if it names the backup envelope, so an ordinary
    // paste is not decoded an extra time on this thread.
    if (!_isByteSource &&
        !_isPublishedImport &&
        isBackupContainerJson(payload)) {
      final message = _backupMessage(AppLocalizations.of(context));
      setState(() {
        if (_isPastedTextSource) {
          _titleListError = message;
        } else {
          _pasteError = message;
        }
      });
      return;
    }
    // A dance link pasted into the text field (issue #2335) is read here, with
    // no network, before any source sees it: the title-list source would
    // otherwise look it up online as a title.
    if (!_isByteSource &&
        publishedBytes == null &&
        looksLikeDanceLink(payload)) {
      return _openDanceLink(payload);
    }
    if (_isPastedTextSource) {
      _cachedPickedBundle = null;
      _bundleMemoText = null;
      return _planTitleList(payload);
    }
    // A spreadsheet is mapped column by column before it is planned (#2329),
    // and a text file label by label (#2330).
    if (_isSpreadsheetSource && _csvMapping == null) {
      return _openCsvMapping(bytes!);
    }
    // A Caller's Companion library often types its English dances "Contra", so
    // the person is asked once per file (ADR-006 W6, Hudson 2026-11-19).
    // Closing the question plans nothing.
    var englishDances = false;
    if (_selected.kind == ImportSourceKind.callersCompanionUsr &&
        _effectiveSharedBundle == null &&
        bytes != null) {
      final asked = _usrEnglishAnswers[bytes];
      if (asked != null) {
        englishDances = asked;
      } else {
        final answer = await _askUsrEnglishDances();
        if (answer == null || !mounted) return;
        _usrEnglishAnswers[bytes] = answer;
        englishDances = answer;
      }
    }
    // Read before the async gaps below: the events preview of a Dance
    // Organiser file needs both (#2807).
    final venueRecords = VenueEntityModeScope.of(context);
    final locale = payLocaleTag(Localizations.localeOf(context));
    final reparse = lessonsReparserOf(context);
    setState(() {
      _phase = _Phase.planning;
      _planError = null;
      _planProgress = null;
      _pasteError = null;
    });
    try {
      final pipeline = ImportPipeline(
        _repos.dances,
        _repos.choreographers,
        difficultyLevels: _repos.difficultyLevels,
      );
      final index = await pipeline.buildDedupeIndex();
      // A spreadsheet carries its decoded text and its column mapping; the
      // other byte source (Caller's Companion `.USR`) carries the raw file on
      // `options['bytes']`; text sources carry the pasted/fetched payload.
      final csvMapping = _csvMapping;
      final request = _isSpreadsheetSource
          ? ImportRequest(
              payload: _csvText,
              options: {CsvAdapter.mappingOption: csvMapping!},
            )
          : _isByteSource
          ? ImportRequest(
              options: {
                'bytes': bytes!,
                if (englishDances)
                  CallersCompanionUsrAdapter.englishDancesOption: true,
              },
            )
          : ImportRequest(payload: payload, uri: _sourceUri);
      // Decide bundle routing once for this plan, from the decoded JSON keys.
      // Byte sources and pasted title lists never carry an archive here.
      if (_isByteSource || _isPublishedImport) {
        _cachedPickedBundle = null;
        _bundleMemoText = null;
      } else if (_seededBundle?.json != payload) {
        _refreshPickedBundle(payload);
      }
      final adapterFactory =
          _effectiveSharedBundle != null &&
              _selected.kind != ImportSourceKind.genericJson
          ? GenericJsonAdapter.new
          : _selected.adapterFactory;
      final planAdapter = adapterFactory();
      final batch = await pipeline.plan(
        planAdapter,
        request,
        index: index,
        preserveCanonicalDifficultyIds: _effectiveSharedBundle != null,
        reparse: reparse,
        onProgress: (done, total) {
          if (!mounted || total == 0) return;
          final fraction = done / total;
          // Repaint per whole percent, not per record: 20,000 records would
          // otherwise be 20,000 rebuilds.
          if ((fraction * 100).floor() ==
              ((_planProgress ?? -1) * 100).floor()) {
            return;
          }
          setState(() => _planProgress = fraction);
        },
      );
      _usrArchive = planAdapter is CallersCompanionUsrAdapter
          ? planAdapter.discoveredArchive
          : null;
      _doDatabase = planAdapter is DanceOrganiserAdapter
          ? planAdapter.discoveredDatabase
          : null;
      _doImportEvents = true;
      _doEventsPreview = await _previewDanceOrganiserEvents(
        _doDatabase,
        venueRecords: venueRecords,
        locale: locale,
      );
      // A shared file's custom field that differs from the caller's goes in
      // under a new key; say so here, before anything is written (INTAKE-2).
      final bundle = _effectiveSharedBundle;
      final metadataNotes = bundle == null
          ? const <ImportIssue>[]
          : await _archiveImporter(pipeline).planMetadataIssues(bundle.archive);
      await _adoptBatch(
        metadataNotes.isEmpty
            ? batch
            : ImportBatchResult(
                records: batch.records,
                errors: batch.errors,
                warnings: [...batch.warnings, ...metadataNotes],
                dedupeIndex: batch.dedupeIndex,
              ),
      );
      // A `.USR`'s rows now live in the batch and its programs in the archive
      // kept above, so nothing later needs the file itself — and it is by far
      // the largest thing this screen holds (~250 MB for a library of tens of
      // thousands of dances, on devices that may be killed for using little
      // more than a gigabyte). Let it go rather than carry it through the
      // review; going back to the input step asks for the file again.
      if (mounted && _usrArchive != null) {
        setState(() => _payloadBytes = null);
      }
    } catch (e, stackTrace) {
      if (!mounted) return;
      // `payload`/`bytes` here is the raw pasted/fetched/file content the user
      // supplied; a parse error from `pipeline.plan` (e.g. an adapter's own
      // ArchiveError) can echo fragments of it (see `docs/dev/localization.md`
      // on `ArchiveError(message:)` carrying internal diagnostics). It's
      // neither redacted by `CrashRedactor` (which only strips DB-known
      // content, emails/phones/paths) nor DB-derived, so only the error's
      // shape is recorded here, not its message (issue #963).
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._plan',
      );
      setState(() {
        _planError = e;
        _phase = _Phase.review;
      });
    }
  }

  /// Reads a picked spreadsheet and opens the map-columns step (#2329). A
  /// file that is too large or not UTF-8 is refused here with its own message,
  /// and nothing is planned.
  Future<void> _openCsvMapping(Uint8List bytes) async {
    final String text;
    String? source;
    var level = 0;
    try {
      if (_selected.kind == ImportSourceKind.textDocument) {
        source = decodeTextDocumentBytes(bytes);
        level = detectTextDocumentDanceLevel(source);
        text = _textDocumentAsCsv(source, level);
      } else {
        text = decodeCsvBytes(bytes);
      }
    } on TextDocumentReadException catch (e, stackTrace) {
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._openCsvMapping',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('import-text-unreadable'),
          content: Text(
            textDocumentReadFailureMessage(AppLocalizations.of(context), e),
          ),
        ),
      );
      return;
    } on CsvReadException catch (e, stackTrace) {
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._openCsvMapping',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('import-csv-unreadable'),
          content: Text(csvReadFailureMessage(AppLocalizations.of(context), e)),
        ),
      );
      return;
    }
    final fields = await _repos.customFieldDefs.listAll();
    final levels = await _repos.difficultyLevels.listAll();
    if (!mounted) return;
    setState(() {
      _csvText = text;
      _textSource = source;
      _textLevel = level;
      _textLevels = source == null
          ? const []
          : [...textDocumentHeadingLevels(source), 0];
      _csvFields = fields;
      _csvLevels = levels;
      _phase = _Phase.mapping;
    });
  }

  /// Reads the text file again with its dances starting at [level], chosen
  /// on the map-labels step. A file that reads past a cap from there is
  /// refused with its message, and the step keeps the last good reading.
  bool _rereadTextDocument(int level) {
    final source = _textSource;
    if (source == null) return false;
    if (level == _textLevel) return true;
    try {
      final text = _textDocumentAsCsv(source, level);
      setState(() {
        _csvText = text;
        _textLevel = level;
      });
      return true;
    } on TextDocumentReadException catch (e, stackTrace) {
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._rereadTextDocument',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('import-text-unreadable'),
          content: Text(
            textDocumentReadFailureMessage(AppLocalizations.of(context), e),
          ),
        ),
      );
      return false;
    }
  }

  /// A text or Markdown file (#2330) as the spreadsheet the map-columns step
  /// reads: its fixed columns named in the UI language, its dances starting
  /// at [level].
  String _textDocumentAsCsv(String source, int level) {
    final l10n = AppLocalizations.of(context);
    return textDocumentToCsv(
      readTextDocument(source, danceLevel: level),
      titleColumn: l10n.csvColumnTitle,
      notesColumn: l10n.csvColumnCallingNotes,
      figuresColumn: l10n.csvColumnFigures,
    );
  }

  /// Plans a pasted list of dance titles (issue #823): each title is matched
  /// against the local collection and, failing that, looked up online and
  /// previewed — but **never committed**. The importable results become ordinary
  /// review rows with the usual dedupe verdicts and per-row actions; the titles
  /// that produced nothing importable are kept in [_titleList] and rendered as
  /// their own informative groups, so no pasted title silently vanishes.
  ///
  /// A hard cap trips before any network access and leaves the user on the input
  /// screen with the list intact.
  Future<void> _planTitleList(String payload) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _phase = _Phase.planning;
      _planError = null;
      _titleListError = null;
      _titleListCancelled = false;
      // Deliberately NOT (0, 0): how many titles need looking up isn't known
      // until the local-match stage has run, and a paste where everything is
      // already in the collection never looks up any. Staying null keeps the
      // generic spinner until the first real progress report arrives.
      _titleListProgress = null;
    });
    try {
      final resolution = await resolveTitleList(
        payload,
        service: widget.onlineService ?? CallersBoxOnline(),
        repos: _repos,
        onProgress: (done, total) {
          if (!mounted || total == 0) return;
          setState(() => _titleListProgress = (done, total));
        },
        isCancelled: () => _titleListCancelled || !mounted,
      );
      if (!mounted) return;
      await _adoptBatch(
        resolution.batch,
        titleList: resolution,
        ambiguousReview: resolution.ambiguousReviewImport,
      );
    } on TitleListTooLargeException catch (e, stackTrace) {
      if (!mounted) return;
      logCaughtError(
        e,
        stackTrace,
        source: 'import_review_screen._planTitleList',
      );
      setState(() {
        _resetToInput();
        _titleListError = titleListTooLargeMessage(l10n, e);
      });
    } on TitleListCancelled {
      // diagnostics: silent — user-initiated cancellation (the `isCancelled`
      // callback tripped), not a failure; nothing to log.
      if (!mounted) return;
      setState(_resetToInput);
    } catch (e, stackTrace) {
      if (!mounted) return;
      // Same pasted-content caution as `_plan` above: `payload` is raw pasted
      // text, so only the error's shape is recorded, not its message.
      logCaughtErrorTypeOnly(
        e,
        stackTrace,
        source: 'import_review_screen._planTitleList',
      );
      setState(() {
        _planError = e;
        _phase = _Phase.review;
        _titleListProgress = null;
      });
    }
  }

  /// Adopts a freshly planned [batch] into the review phase: default choices,
  /// the local title lookup for candidate names, and the issue #686 confident
  /// diffs. Shared by the adapter path and the title-list path so the two can
  /// never drift in how a planned record is presented.
  ///
  /// [titleList] is the pasted-title resolution that produced [batch], or null
  /// for every other source. It is assigned **here**, alongside `_batch`, rather
  /// than by the caller, so the invariant *"`_titleList` always describes the
  /// current `_batch`"* holds by construction: adopting any batch without one
  /// clears it. A `_titleList` that outlived its plan would render another
  /// source's review with this one's already-owned / not-found groups and
  /// summary counts (raised in review of PR #842).
  ///
  /// That leak is **latent today, not live**: `_titleList` only becomes non-null
  /// immediately before this method moves the screen to [_Phase.review], and
  /// there is no route from a *successful* review back to [_Phase.input] — the
  /// only returns are the cap refusal and the cancel (which clears it), plus the
  /// error screen's back-to-input button, which is unreachable after a success. So no
  /// plan can currently start with a stale value. Coupling the two assignments
  /// is deliberate precisely because that argument is incidental: adding a
  /// back-to-input affordance to the grouped review — a plausible next change —
  /// would otherwise make the leak live, and nothing would have caught it.
  Future<void> _adoptBatch(
    ImportBatchResult batch, {
    TitleListResolution? titleList,
    AmbiguousReviewImport? ambiguousReview,
  }) async {
    final titles = batch.records.isEmpty
        // Nothing to review means nothing to name: `_titlesById` only labels
        // candidate, possible-title and re-import targets on a row, so loading
        // the collection's
        // titles for an empty batch is a read whose result is never read.
        ? const <String, String>{}
        : {
            for (final e in await _repos.dances.listIdsAndTitles())
              e.id: e.title,
          };
    final confidentDiffs = await _computeConfidentDiffs(batch);
    final targetFacts = await _loadTargetFacts(batch, titles);
    final formChanges = await _computeReimportFormChanges(batch);
    if (!mounted) return;
    setState(() {
      _batch = batch;
      // Set together with _batch, never separately — see this method's doc.
      _titleList = titleList;
      _ambiguousReview = ambiguousReview;
      _titlesById = titles;
      _confidentDiffs = confidentDiffs;
      _leftOutPassages = const {};
      _targetFacts = targetFacts;
      _reimportFormChanges = formChanges;
      _ambiguousGroupOfRow = _groupsForBatch(batch, ambiguousReview);
      _programLineOfRow = _programLinesForBatch(batch, ambiguousReview);
      _choices = [for (final plan in batch.records) _defaultChoice(plan)];
      _doFacts = [
        for (final plan in batch.records) danceOrganiserFactsOf(plan.draft.raw),
      ];
      _clearDanceOrganiserFilters();
      if (ambiguousReview != null) {
        for (var i = 0; i < _choices.length; i++) {
          if (_ambiguousGroupOfRow[i] != null) {
            _choices[i].kind = _ActionKind.skip;
          }
        }
      }
      _committed.clear();
      _reviewSelectedRows = null;
      _editCommittedCcDanceIds.clear();
      _editCommittedDoDanceIds.clear();
      _editReimportedCcDanceIds.clear();
      _titleListProgress = null;
      _phase = _Phase.review;
    });
  }

  /// Seeds the review directly from a [ProgramAmbiguousImport] (issue #943):
  /// flattens every line's previewed candidates into one batch, in line order,
  /// via [_adoptBatch] — then forces every row's choice to skip regardless of
  /// its verdict's usual default. Unlike every other source, nothing here
  /// should ever auto-select: an ambiguous program line has no single
  /// "obvious" candidate by definition (that is precisely why it is
  /// ambiguous), so [_defaultChoice]'s isNew → create default would otherwise
  /// silently import the FIRST candidate of every line the instant the review
  /// opens.
  Future<void> _adoptProgramAmbiguousSeed(ProgramAmbiguousImport seed) async {
    final review = seed.reviewImport;
    final records = [for (final group in review.groups) ...group.candidates];
    await _adoptBatch(
      ImportBatchResult(records: records),
      ambiguousReview: review,
    );
    if (!mounted) return;
    setState(() {
      for (final choice in _choices) {
        choice.kind = _ActionKind.skip;
      }
    });
  }

  /// Returns to the input step, discarding the planned batch and everything
  /// describing it.
  ///
  /// The counterpart to [_adoptBatch]: that method sets [_batch] and
  /// [_titleList] together, this one clears them together. **Every** path back
  /// to [_Phase.input] routes through here — both back-to-input buttons, the
  /// cap refusal, and the cancel — because clearing discipline spread across
  /// call sites is precisely what caused the leak raised in review of PR #842,
  /// and a manual exit that merely *looks* equivalent is how the same defect
  /// came back a second time. A fifth exit added later gets the invariant for
  /// free.
  ///
  /// Deliberately does not clear [_titleListError]: the cap refusal resets and
  /// *then* sets it, and the message belongs to the input step it returns to.
  ///
  /// Caller is responsible for being inside a [setState].
  void _resetToInput() {
    if (_isPublishedImport && widget.publishedCollectionService != null) {
      _showPublishedCatalog = true;
      _publishedEntry = null;
      _publishedArchiveBytes = null;
      _selected = widget.sources.firstWhere(
        (source) => source.preselected,
        orElse: () => widget.sources.first,
      );
      _sourceManuallySelected = false;
      _cachedPickedBundle = null;
      _pasteController.clear();
      _dropTextFile();
    }
    _phase = _Phase.input;
    _doFacts = const [];
    _doDatabase = null;
    _doEventsPreview = null;
    _doImportEvents = true;
    // The next plan reads the file again (its bytes are released after a
    // plan), so a kept archive could only offer the last file's sets.
    _usrArchive = null;
    _clearDanceOrganiserFilters();
    _csvMapping = null;
    _csvText = null;
    _textSource = null;
    _batch = null;
    _reviewSelectedRows = null;
    _titleList = null;
    _programLineOfRow = const [];
    _ambiguousGroupOfRow = const [];
    _ambiguousReview = null;
    _titleListProgress = null;
    _planError = null;
    // _cachedPickedBundle does not need explicit clearing here; _plan
    // re-derives it from the text it is about to plan (memoised on the
    // text, so an unchanged text is not decoded again).
  }

  List<String?> _groupsForBatch(
    ImportBatchResult batch,
    AmbiguousReviewImport? review,
  ) {
    if (review == null) return const [];
    return [for (final plan in batch.records) _groupForPlan(plan, review)];
  }

  String? _groupForPlan(ImportRecordPlan plan, AmbiguousReviewImport review) {
    for (final group in review.groups) {
      if (group.candidates.any((candidate) => identical(candidate, plan))) {
        return group.id;
      }
    }
    return null;
  }

  List<int?> _programLinesForBatch(
    ImportBatchResult batch,
    AmbiguousReviewImport? review,
  ) {
    if (review == null) return const [];
    return [
      for (final plan in batch.records) _programLineForPlan(plan, review),
    ];
  }

  int? _programLineForPlan(
    ImportRecordPlan plan,
    AmbiguousReviewImport review,
  ) {
    final group = _groupForPlan(plan, review);
    return group == null ? null : review.programLineIndexByGroup[group];
  }

  /// [_reimportFormChanges] for [batch]: each re-import row's change of form,
  /// read off the commit's own [withReimportedChoreography] through
  /// [reimportFormChange], so the row says exactly what Import will do. The
  /// targets are read in one batched [DanceRepository.getByIds], so a large
  /// re-import does not wait on a read per row.
  Future<Map<int, ReimportFormChange>> _computeReimportFormChanges(
    ImportBatchResult batch,
  ) async {
    final targetIds = {
      for (final record in batch.records)
        if (record.verdict.kind == DedupeKind.reimport)
          ?record.verdict.targetDanceId,
    };
    if (targetIds.isEmpty) return const {};
    final targets = {
      for (final dance in await _repos.dances.getByIds(targetIds))
        dance.id: dance,
    };
    final changes = <int, ReimportFormChange>{};
    for (var i = 0; i < batch.records.length; i++) {
      final verdict = batch.records[i].verdict;
      if (verdict.kind != DedupeKind.reimport) continue;
      final target = targets[verdict.targetDanceId];
      if (target == null) continue;
      final change = reimportFormChange(target, batch.records[i].draft.dance);
      if (change != null) changes[i] = change;
    }
    return changes;
  }

  /// Reads [_reimportFormChanges] again after Import and edit wrote one row,
  /// which can change the form of a dance another row re-imports onto. A
  /// failed read keeps the map it had: it is logged, and the commit it
  /// follows has already succeeded.
  Future<void> _refreshReimportFormChanges() async {
    final batch = _batch;
    if (batch == null) return;
    try {
      final changes = await _computeReimportFormChanges(batch);
      if (!mounted || !identical(batch, _batch)) return;
      setState(() => _reimportFormChanges = changes);
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'import_review_screen.reimport_form_changes',
      );
    }
  }

  /// Computes the issue #686 figure-level diff for every confident
  /// title+author candidate ([DedupeCandidate.confident]) of every row,
  /// against that candidate's own stored [Dance] (#3119 F26: not only the
  /// first, since several editions of one dance can all be confident). A
  /// candidate whose dance can no longer be loaded (deleted mid-review) is
  /// simply absent from the result — [_buildActions] falls back to the plain
  /// (pre-#686) link option for it.
  ///
  /// Reuses the app's own [TaxonomyRegistry.anyForm], the live renderer
  /// (`UserFiguresScope.rendererOf`) and the currently active [Dialect] — the
  /// comparison itself never depends on the dialect (see [diffFigures]'s doc
  /// comment); the dialect only shapes the display text of any lines actually
  /// rendered.
  Future<Map<int, Map<String, FigureDiffResult>>> _computeConfidentDiffs(
    ImportBatchResult batch,
  ) async {
    // Only ever touch [ActiveDialectScope] when at least one row actually has
    // a confident match to diff — a batch with none (the common case) never
    // requires it as an ancestor. Read it synchronously, before any `await`
    // below, so this never uses [context] across an async gap.
    final hasConfidentMatch = batch.records.any(
      (r) => r.verdict.hasConfidentMatch,
    );
    if (!hasConfidentMatch) return const {};
    final dialects = ActiveDialectScope.of(context);
    final renderer = UserFiguresScope.rendererOf(context);
    final decimals = DecimalTurnsScope.of(context);
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    final diffs = <int, Map<String, FigureDiffResult>>{};
    for (var i = 0; i < batch.records.length; i++) {
      if (!mounted) return diffs;
      final verdict = batch.records[i].verdict;
      if (!verdict.hasConfidentMatch) continue;
      // As the import would store it: a borrowed figure a twin maps fully is
      // compared as that twin (ADR-010 §4.6), as the stored dance holds it.
      final draftDance = upgradeBorrowedTwins(
        batch.records[i].draft.dance,
      ).dance;
      for (final candidate in verdict.candidates) {
        if (!candidate.confident) continue;
        if (!mounted) return diffs;
        final target = await _repos.dances.getById(candidate.danceId);
        if (target == null) continue;
        (diffs[i] ??= {})[candidate.danceId] = diffFigures(
          // A preview diff only. An undecodable side has no figures to show, so
          // the diff renders as all-added; telling the user *why* is surfacing
          // work and is deliberately not done here.
          oldFigures: switch (target.figuresSource) {
            DecodedFigures(:final figures) => figures,
            UnreadableFigures() => const <Figure>[],
          },
          oldStructure: target.phraseStructure,
          oldFreeForm: target.isFreeForm,
          newFigures: switch (draftDance.figuresSource) {
            DecodedFigures(:final figures) => figures,
            UnreadableFigures() => const <Figure>[],
          },
          newStructure: draftDance.phraseStructure,
          newFreeForm: draftDance.isFreeForm,
          taxonomy: shippedTaxonomies.anyForm,
          renderer: renderer,
          // Lark and robin when the incoming dance's choreographer asked.
          dialect: dialectForDance(
            dialects.wordingForDance(draftDance),
            title: draftDance.title,
            authorNames: batch.records[i].draft.authorNames,
          ),
          decimals: decimals,
          canonicalDiscouragedTerms: canonicalDiscouragedTerms,
        );
      }
    }
    return diffs;
  }

  /// The existing dances row [plan] offers to replace or link to, in the
  /// order its options list them: its fuzzy candidates, then its possible
  /// matches under another title (#1907) not already among them.
  static List<String> _offeredTargetIds(DedupeVerdict verdict) => [
    for (final c in verdict.candidates) c.danceId,
    for (final id in verdict.possibleMatchIds)
      if (!verdict.candidates.any((c) => c.danceId == id)) id,
  ];

  /// Loads [ImportTargetFacts] for every target that shares its title with
  /// another target its row offers (#3119 F26). [titles] is the id → title
  /// lookup [_adoptBatch] built. A batch where no row offers two targets
  /// under one title (the common case) reads nothing.
  Future<Map<String, ImportTargetFacts>> _loadTargetFacts(
    ImportBatchResult batch,
    Map<String, String> titles,
  ) async {
    final wanted = <String>{
      for (final plan in batch.records)
        ...sameTitleImportTargets(
          _offeredTargetIds(plan.verdict),
          (id) => titles[id] ?? id,
        ),
    };
    if (wanted.isEmpty) return const {};
    final authorNames = <String, String?>{};
    final facts = <String, ImportTargetFacts>{};
    for (final id in wanted) {
      if (!mounted) return facts;
      final loaded = await loadImportTargetFacts(
        _repos,
        id,
        authorNames: authorNames,
      );
      if (loaded != null) facts[id] = loaded;
    }
    return facts;
  }

  _RowChoice _defaultChoice(ImportRecordPlan plan) {
    switch (plan.verdict.kind) {
      case DedupeKind.isNew:
        // A Dance Organiser file starts with Hume's shipped repertoire, mixed
        // with the caller's own and unmarked, so its review opens with nothing
        // selected; the filters choose (maintainer decision 1 on #2806).
        if (danceOrganiserFactsOf(plan.draft.raw) != null) {
          return _RowChoice(_ActionKind.skip);
        }
        return _RowChoice(_ActionKind.create);
      case DedupeKind.reimport:
        // Default to keep-local (skip) so a re-import never silently changes
        // the dance (issue #446). The target id is retained so the user can
        // deliberately choose "Re-import onto …".
        return _RowChoice(_ActionKind.skip, plan.verdict.targetDanceId);
      case DedupeKind.ambiguous:
        return _RowChoice(_ActionKind.skip);
    }
  }

  bool _hasBulkTargets(ImportBatchResult batch) => batch.records.any(
    (r) =>
        r.verdict.kind == DedupeKind.reimport ||
        r.verdict.isAmbiguous ||
        _titleUnchecked(r),
  );

  /// Whether [plan] would import as new only because its title could not be
  /// compared (#3119 F28): written wholly in a script [normalizeTitle] folds
  /// away, such as Japanese, so its dedupe key is empty and it never matches
  /// (#1443, unchanged; [normalizeTitle] is also the sync title key). A title
  /// with no letters at all, such as `???`, is not one: there is nothing
  /// there to check. Such a row is labelled, and "Skip all possible matches"
  /// skips it (the maintainer's decision on #3119, option A).
  static bool _titleUnchecked(ImportRecordPlan plan) {
    if (plan.verdict.kind != DedupeKind.isNew) return false;
    final title = plan.draft.dance.title;
    return normalizeTitle(title).isEmpty && _letterRe.hasMatch(title);
  }

  static final RegExp _letterRe = RegExp(r'\p{L}', unicode: true);

  /// Sets every not-yet-committed row whose verdict is [kind] in one pass.
  /// Rows already committed through Edit are left alone. A re-import row keeps
  /// its target id whichever way it is set, as [_defaultChoice] does, and its
  /// Also update title and credit box as the user left it.
  void _setAllMatched(ImportBatchResult batch, _ActionKind action) {
    setState(() {
      _choices = [
        for (var i = 0; i < _choices.length; i++)
          if (_committed.contains(i))
            _choices[i]
          else if (batch.records[i].verdict.kind == DedupeKind.reimport)
            _RowChoice(action, batch.records[i].verdict.targetDanceId)
              ..alsoTitleAndCredit = _choices[i].alsoTitleAndCredit
          else
            _choices[i],
      ];
    });
  }

  void _skipAllAmbiguous(ImportBatchResult batch) {
    setState(() {
      _choices = [
        for (var i = 0; i < _choices.length; i++)
          if (!_committed.contains(i) &&
              (batch.records[i].verdict.isAmbiguous ||
                  _titleUnchecked(batch.records[i])))
            _RowChoice(_ActionKind.skip)
          else
            _choices[i],
      ];
    });
  }

  /// Puts the Dance Organiser filters back to none. They describe one batch:
  /// a format or style the next file does not have would filter by a value
  /// its dropdown cannot show. Caller is inside a [setState].
  void _clearDanceOrganiserFilters() {
    _doHasInstructions = false;
    _doFormat = null;
    _doStyle = null;
    _doMinCalled.clear();
  }

  /// The filter [_doFacts] and the Dance Organiser filter controls select.
  DanceOrganiserFilter get _danceOrganiserFilter => DanceOrganiserFilter(
    hasInstructions: _doHasInstructions,
    minCalled: int.tryParse(_doMinCalled.text.trim()),
    formats: {?_doFormat},
    styles: {?_doStyle},
  );

  /// Selects, among the rows not yet written that would import as new
  /// dances, exactly those the filters match, and unselects the rest. Rows
  /// that match a dance already in the collection keep their own choice.
  void _selectDanceOrganiserMatching(ImportBatchResult batch) {
    final matching = danceOrganiserRowsMatching(
      _doFacts,
      _danceOrganiserFilter,
    );
    _setDanceOrganiserSelection(batch, matching);
  }

  void _setDanceOrganiserSelection(ImportBatchResult batch, Set<int> rows) {
    setState(() {
      for (var i = 0; i < _choices.length; i++) {
        if (_committed.contains(i) || _doFacts[i] == null) continue;
        if (batch.records[i].verdict.kind != DedupeKind.isNew) continue;
        _choices[i].kind = rows.contains(i)
            ? _ActionKind.create
            : _ActionKind.skip;
      }
    });
  }

  /// The filters a Dance Organiser review opens with (#2806): nothing is
  /// selected until the caller chooses, by these or row by row.
  Widget _buildDanceOrganiserFilters(
    BuildContext context,
    ImportBatchResult batch,
  ) {
    final l10n = AppLocalizations.of(context);
    final formats = {
      for (final f in _doFacts)
        if (f != null && f.format.isNotEmpty) f.format,
    }.toList()..sort();
    final styles = {
      for (final f in _doFacts)
        if (f != null && f.style.isNotEmpty) f.style,
    }.toList()..sort();
    final selected = [
      for (var i = 0; i < _choices.length; i++)
        if (_doFacts[i] != null && _choices[i].kind != _ActionKind.skip) i,
    ].length;
    final total = _doFacts.where((f) => f != null).length;
    // The file's own formats and styles: as many as the caller's data holds.
    List<AppDropdownEntry<String?>> entries(List<String> values) => [
      AppDropdownEntry<String?>(
        value: null,
        label: l10n.importDanceOrganiserFilterAny,
      ),
      for (final v in values) AppDropdownEntry<String?>(value: v, label: v),
    ];
    return Card(
      key: const ValueKey('do-filters'),
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.importDanceOrganiserFiltersTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.importDanceOrganiserFiltersHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            CheckboxListTile(
              key: const ValueKey('do-filter-instructions'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _doHasInstructions,
              title: Text(l10n.importDanceOrganiserFilterHasInstructions),
              onChanged: (v) => setState(() => _doHasInstructions = v ?? false),
            ),
            TextField(
              key: const ValueKey('do-filter-min-called'),
              controller: _doMinCalled,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: l10n.importDanceOrganiserFilterMinCalled,
                helperText: l10n.importDanceOrganiserFilterMinCalledHelp,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppDropdownField<String?>(
              key: const ValueKey('do-filter-format'),
              value: _doFormat,
              decoration: InputDecoration(
                labelText: l10n.importDanceOrganiserFilterFormat,
              ),
              filterable: true,
              entries: entries(formats),
              onChanged: (v) => setState(() => _doFormat = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppDropdownField<String?>(
              key: const ValueKey('do-filter-style'),
              value: _doStyle,
              decoration: InputDecoration(
                labelText: l10n.importDanceOrganiserFilterStyle,
              ),
              filterable: true,
              entries: entries(styles),
              onChanged: (v) => setState(() => _doStyle = v),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.tonal(
                  key: const ValueKey('do-filter-select'),
                  style: tonalButtonStyle(Theme.of(context).colorScheme),
                  onPressed: _danceOrganiserFilter.isEmpty
                      ? null
                      : () => _selectDanceOrganiserMatching(batch),
                  child: Text(l10n.importDanceOrganiserSelectMatching),
                ),
                TextButton(
                  key: const ValueKey('do-filter-select-none'),
                  onPressed: selected == 0
                      ? null
                      : () => _setDanceOrganiserSelection(batch, const {}),
                  child: Text(l10n.importDanceOrganiserSelectNone),
                ),
                Text(
                  l10n.importDanceOrganiserSelectedCount(selected, total),
                  key: const ValueKey('do-selected-count'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Bulk controls above the rows, so a large re-import is not one tap per row.
  /// Shown only when the batch has a re-import match or a possible match (an
  /// ambiguous verdict; a row with only possible matches under another title,
  /// #1907, is not one and is never swept), or a title the duplicate check
  /// could not compare ([_titleUnchecked], #3119), which "Skip all possible
  /// matches" sweeps with them. The per-row defaults are unchanged (#446); these only rewrite the choices.
  Widget _buildBulkControls(BuildContext context, ImportBatchResult batch) {
    final l10n = AppLocalizations.of(context);
    final hasReimport = batch.records.any(
      (r) => r.verdict.kind == DedupeKind.reimport,
    );
    final hasAmbiguous = batch.records.any(
      (r) => r.verdict.isAmbiguous || _titleUnchecked(r),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (hasReimport) ...[
            Text(l10n.importReviewBulkSetAllLabel),
            OutlinedButton(
              key: const ValueKey('import-bulk-reimport'),
              onPressed: () => _setAllMatched(batch, _ActionKind.reimport),
              child: Text(l10n.importReviewBulkReimport),
            ),
            OutlinedButton(
              key: const ValueKey('import-bulk-skip'),
              onPressed: () => _setAllMatched(batch, _ActionKind.skip),
              child: Text(l10n.importReviewBulkSkip),
            ),
          ],
          if (hasAmbiguous)
            OutlinedButton(
              key: const ValueKey('import-bulk-skip-ambiguous'),
              onPressed: () => _skipAllAmbiguous(batch),
              child: Text(l10n.importReviewBulkSkipAmbiguous),
            ),
        ],
      ),
    );
  }

  /// Builds the committed [ImportRecordPlan] for row [i] from its chosen
  /// resolution, together with the [DedupeResolution] the core pipeline needs
  /// (only for the ambiguous link/duplicate choices; `null` otherwise). Returns
  /// `null` for a skipped row, which is never written. The core pipeline honours
  /// resolutions only for ambiguous verdicts, so create/reimport/link/duplicate
  /// are expressed directly. Shared by [_buildCommitBatch] (batch import) and
  /// [_editRow] (single-row edit) so the two paths can never drift.
  (ImportRecordPlan, DedupeResolution?)? _planForRow(int i) {
    final record = _batch!.records[i];
    final draft = _draftOf(i);
    final choice = _choices[i];
    switch (choice.kind) {
      case _ActionKind.create:
        return (
          ImportRecordPlan(draft: draft, verdict: DedupeVerdict.isNew()),
          null,
        );
      case _ActionKind.reimport:
        return (
          ImportRecordPlan(
            draft: draft,
            verdict: DedupeVerdict.reimport(
              choice.linkTargetId!,
              alsoTitleAndCredit: choice.alsoTitleAndCredit,
            ),
          ),
          null,
        );
      case _ActionKind.link:
        return (
          ImportRecordPlan(
            draft: draft,
            verdict: DedupeVerdict.ambiguous(record.verdict.candidates),
          ),
          DedupeResolution.link(choice.linkTargetId!),
        );
      case _ActionKind.duplicate:
        return (
          ImportRecordPlan(
            draft: draft,
            verdict: DedupeVerdict.ambiguous(const []),
          ),
          DedupeResolution.duplicate(),
        );
      case _ActionKind.variation:
        return (
          ImportRecordPlan(
            draft: draft,
            verdict: DedupeVerdict.ambiguous(record.verdict.candidates),
          ),
          DedupeResolution.variation(
            choice.linkTargetId!,
            linkBack: choice.linkBack,
          ),
        );
      case _ActionKind.skip:
        return null;
    }
  }

  /// Builds the batch actually committed plus its resolutions map; skipped
  /// rows are omitted so nothing is written for them. Also returns, in acted
  /// order, which original row index produced each acted entry — needed by
  /// [_commit] to map a [ImportReviewScreen.programAmbiguousImport] seed's
  /// committed ids back to its line indices (issue #943).
  ///
  /// Within one program-ambiguity line ([_programLineOfRow]), only the FIRST
  /// non-skip row is honoured — including one already committed via the
  /// per-row Edit action. A user who set more than one candidate to a
  /// non-skip action would otherwise import the same pasted line twice, which
  /// [ProgramAmbiguousLine]'s own doc comment says can never happen. This is a
  /// backstop, not a UI affordance: the candidate rows have no mutual-exclusion
  /// control of their own, and every one is an ordinary review row.
  (ImportBatchResult, Map<int, DedupeResolution>, int, List<int>)
  _buildCommitBatch() {
    final batch = _batch!;
    final acted = <ImportRecordPlan>[];
    final actedRowIndices = <int>[];
    final resolutions = <int, DedupeResolution>{};
    // Seed with groups whose candidate already committed via per-row Edit, so
    // a different candidate for the same ambiguity group can never ALSO import here.
    final decidedAmbiguousGroups = <String>{};
    for (var i = 0; i < batch.records.length; i++) {
      if (!_committed.contains(i) || i >= _ambiguousGroupOfRow.length) {
        continue;
      }
      final group = _ambiguousGroupOfRow[i];
      if (group != null) decidedAmbiguousGroups.add(group);
    }
    var skipped = 0;
    for (var i = 0; i < batch.records.length; i++) {
      // Rows already committed via the per-row Edit action are excluded so the
      // batch import never writes them twice.
      if (_committed.contains(i)) continue;
      final planned = _planForRow(i);
      if (planned == null) {
        skipped++;
        continue;
      }
      if (i < _ambiguousGroupOfRow.length &&
          _ambiguousGroupOfRow[i] != null &&
          !decidedAmbiguousGroups.add(_ambiguousGroupOfRow[i]!)) {
        // Another candidate for this group already committed to a non-skip
        // choice (or committed on its own via Edit); this one no-ops.
        skipped++;
        continue;
      }
      final (plan, resolution) = planned;
      final j = acted.length;
      acted.add(plan);
      actedRowIndices.add(i);
      if (resolution != null) resolutions[j] = resolution;
    }
    return (
      ImportBatchResult(records: acted),
      resolutions,
      skipped,
      actedRowIndices,
    );
  }

  /// `externalId → danceId` for each re-import row: its verdict's target,
  /// which Skip leaves as it is (INTAKE-1). The program-carrying importers
  /// link a slot through this map when the batch commit did not write that
  /// slot's dance, so a skipped re-import no longer turns the dance's slots
  /// into text (a "not imported" placeholder in a shared program, the
  /// dance's title from a `.USR`). A row the commit did write wins over
  /// this map in the importer, and so does a `.USR` row committed through Edit
  /// (`earlierDanceIds`).
  Map<String, String> _slotDanceIdsOutsideCommit() => {
    for (final record in _batch!.records)
      if (record.verdict.kind == DedupeKind.reimport &&
          record.verdict.targetDanceId != null &&
          (record.draft.raw.externalId ?? '').isNotEmpty)
        record.draft.raw.externalId!: record.verdict.targetDanceId!,
  };

  /// The answer to [_askUsrEnglishDances] for each file it was asked about,
  /// so trying the same file again (after a plan that failed) does not ask
  /// again. Weakly held: the answer must not keep a released file alive.
  final Expando<bool> _usrEnglishAnswers = Expando<bool>();

  /// Whether a Caller's Companion file's dances are English country dances:
  /// true reads every dance as English, a square as one in a square set,
  /// false reads them by
  /// their Type, and null (the question closed) plans nothing.
  Future<bool?> _askUsrEnglishDances() {
    final l10n = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      animationStyle: AppMotion.styleFor(context),
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('import-usr-english-question'),
        title: Text(l10n.importUsrEnglishTitle),
        content: Text(l10n.importUsrEnglishBody),
        actions: [
          TextButton(
            key: const ValueKey('import-usr-english-no'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.importUsrEnglishNo),
          ),
          FilledButton(
            key: const ValueKey('import-usr-english-yes'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.importUsrEnglishYes),
          ),
        ],
      ),
    );
  }

  /// Asks before Import and edit writes onto [matchedTitle]'s dance. A
  /// re-import ([choice] is [_ActionKind.reimport]) says it replaces only the
  /// choreography, plus the title and credit when its box is ticked, and
  /// names what a change of the dance's form removes ([formChange]) in the
  /// row's own words; a link says it replaces the dance.
  Future<bool?> _confirmEditOverwrite(
    String matchedTitle,
    _RowChoice choice, {
    ReimportFormChange? formChange,
  }) {
    final l10n = AppLocalizations.of(context);
    final reimport = choice.kind == _ActionKind.reimport;
    final formNotice = reimport ? danceReimportNotice(l10n, formChange) : null;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('import-edit-overwrite-confirm'),
        title: Text(
          reimport
              ? l10n.importReviewEditReimportTitle
              : l10n.importReviewEditOverwriteTitle,
        ),
        content: Text(
          [
            !reimport
                ? l10n.importReviewEditOverwriteBody(matchedTitle)
                : choice.alsoTitleAndCredit
                ? l10n.importReviewEditReimportTitleAndCreditBody(matchedTitle)
                : l10n.importReviewEditReimportBody(matchedTitle),
            // Which of several same-titled dances is overwritten (#3119 F26).
            ?_targetDetails(l10n, '${choice.linkTargetId}'),
            ?formNotice,
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: destructiveFilledButtonStyle(
              Theme.of(dialogContext).colorScheme,
            ),
            key: const ValueKey('import-edit-overwrite-continue'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.importReviewEditOverwriteConfirm),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
  }

  /// Commits just row [i] on its own (honouring its chosen resolution) and then
  /// opens the freshly committed dance in the [DanceEditorScreen] — the
  /// one-click "import + edit" affordance (issue #266). The row is marked
  /// committed so the batch [_commit] never writes it again, and the live
  /// Collection is refreshed both after the commit and after the editor returns.
  Future<void> _editRow(int i) async {
    if (_effectiveSharedBundle != null) return;
    final planned = _planForRow(i);
    // Edit is disabled for skipped rows, so there is nothing to commit.
    if (planned == null) return;
    final (plan, resolution) = planned;

    // Re-import and Link write onto the matched dance the moment this row is
    // written, and that write is outside the batch Undo, so ask first. Asked
    // before the phase changes so Cancel leaves the screen untouched.
    final choice = _choices[i];
    if (choice.kind == _ActionKind.reimport ||
        choice.kind == _ActionKind.link) {
      final targetId = choice.linkTargetId;
      final confirmed = await _confirmEditOverwrite(
        '${_titlesById[targetId] ?? targetId}',
        choice,
        formChange: _reimportFormChanges[i],
      );
      if (confirmed != true || !mounted) return;
    }

    widget.onCommitStateChanged?.call(true);
    setState(() {
      _commitProgress = null;
      _phase = _Phase.committing;
    });
    // Edit is a single-dance affordance: it commits the dance alone. The
    // Caller's Companion `.USR` source's programs and related dances remain the
    // batch Import button's responsibility, but its dance goes through the
    // `.USR` importer, which creates the definitions behind the file's user
    // fields first — the repository refuses a value for a field that does not
    // exist, so a plain pipeline commit failed every dance that had one — and
    // the published sources its book references cite (#1974).
    final pipeline = ImportPipeline(
      _repos.dances,
      _repos.choreographers,
      difficultyLevels: _repos.difficultyLevels,
    );
    final isUsr = _selected.adapterFactory() is CallersCompanionUsrAdapter;
    // A spreadsheet row carries placeholder tag and field ids that only the
    // CSV importer resolves (#2329); a plain pipeline commit would be refused.
    final csvMapping = _selected.adapterFactory() is CsvAdapter
        ? _csvMapping
        : null;
    // A Dance Organiser row carries placeholder field and source ids that only
    // its importer resolves (#2806).
    final isDanceOrganiser =
        _selected.adapterFactory() is DanceOrganiserAdapter;
    // A spreadsheet row's commit, for the custom-field notice after it.
    CsvImportSession? csvResult;
    // A Dance Organiser row's commit, for the custom-field notice after it.
    DanceOrganiserImportResult? doResult;
    try {
      final rowBatch = ImportBatchResult(records: [plan]);
      final now = DateTime.now().toUtc();
      final resolutions = resolution == null
          ? const <int, DedupeResolution>{}
          : {0: resolution};
      final defaultTagIds = await resolveDefaultImportTagIds(_repos);
      final session = isUsr
          ? await CallersCompanionUsrImporter(
              pipeline,
              _repos.programs,
              _repos.venues,
              _repos.customFieldDefs,
              publishedSources: _repos.publishedSources,
              difficultyLevels: _repos.difficultyLevels,
            ).commitDances(
              rowBatch,
              now: now,
              newId: uuidV4,
              resolutions: resolutions,
              defaultTagIds: defaultTagIds,
            )
          : isDanceOrganiser
          ? (doResult = await _danceOrganiserImporter(pipeline).commit(
              rowBatch,
              now: now,
              newId: uuidV4,
              resolutions: resolutions,
              defaultTagIds: defaultTagIds,
            )).session
          : csvMapping != null
          ? (csvResult = await _commitCsvForEdit(
              pipeline,
              rowBatch,
              csvMapping,
              now: now,
              resolutions: resolutions,
              defaultTagIds: defaultTagIds,
            )).session
          : await pipeline.commit(
              rowBatch,
              now: now,
              newId: uuidV4,
              resolutions: resolutions,
              defaultTagIds: defaultTagIds,
            );
      if (!mounted) return;
      final committed = session.records
          .where((r) => r.succeeded && r.action != CommitAction.skip)
          .toList();
      final danceId = committed.isEmpty ? null : committed.first.danceId;
      if (danceId == null) {
        setState(() => _phase = _Phase.review);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const ValueKey('import-edit-error'),
            content: Text(AppLocalizations.of(context).importReviewEditError),
          ),
        );
        return;
      }
      markLessonsUsed(context, batch: rowBatch, session: session);
      final ccDanceId = committed.first.externalId;
      setState(() {
        _phase = _Phase.review;
        _committed.add(i);
        final doIdentity = isDanceOrganiser
            ? danceOrganiserIdentityOf(plan.draft.raw)
            : null;
        if (doIdentity != null) {
          _editCommittedDoDanceIds[DanceOrganiserDanceKey(
                doIdentity.title,
                doIdentity.format,
                doIdentity.style,
              )] =
              danceId;
        }
        if (isUsr && ccDanceId != null && ccDanceId.isNotEmpty) {
          _editCommittedCcDanceIds[ccDanceId] = danceId;
          if (committed.first.action == CommitAction.reimport) {
            _editReimportedCcDanceIds.add(ccDanceId);
          }
        }
      });
      // After the committing view has gone, so no spinner runs behind it.
      final createdField =
          (csvResult?.createdFieldIds.isNotEmpty ?? false) ||
          doResult?.createdFieldId != null;
      if (createdField) {
        await _noticeCreatedFields(createdField);
        if (!mounted) return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DanceEditorScreen(danceId: danceId),
        ),
      );
      if (!mounted) return;
      // The write and the edit can change the form of a dance another row
      // re-imports onto, so what those rows say it removes is read again.
      await _refreshReimportFormChanges();
    } catch (e, stackTrace) {
      if (!mounted) return;
      if (kDebugMode) {
        debugPrint('Import commit-for-edit failed: $e\n$stackTrace');
      }
      logCaughtError(e, stackTrace, source: 'import_review_screen._editRow');
      setState(() => _phase = _Phase.review);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('import-edit-error'),
          content: Text(AppLocalizations.of(context).importReviewImportError),
        ),
      );
    } finally {
      widget.onCommitStateChanged?.call(false);
    }
  }

  /// The importer a Dance Organiser commit goes through (#2806): it resolves
  /// the level field and the collections' published sources first.
  DanceOrganiserImporter _danceOrganiserImporter(ImportPipeline pipeline) =>
      DanceOrganiserImporter(
        pipeline,
        _repos.customFieldDefs,
        _repos.publishedSources,
        programStore: _repos.programs,
        venueStore: _repos.venues,
        runWork: importWorkRunner,
      );

  /// The words an imported event's notes and fallback title are written in:
  /// the app's language (#2807).
  static DanceOrganiserEventLabels _danceOrganiserLabels(
    AppLocalizations l10n,
  ) => DanceOrganiserEventLabels(
    time: l10n.importDanceOrganiserEventTimeLabel,
    fee: l10n.importDanceOrganiserEventFeeLabel,
    untitled: l10n.importDanceOrganiserEventUntitled,
  );

  /// The dances already in the collection that the rows left at Skip match,
  /// by Dance Organiser identity: a row whose one candidate is confident
  /// (same title and author), or, for a row that names no author, has the
  /// row's title, names it. So a file imported again for its events, with its dances
  /// already in, still links each slot (and its calling history) to the
  /// dance (#2807). Rows written by this commit or an earlier **Import and
  /// edit** are not here: those wrote their own dance.
  Map<DanceOrganiserDanceKey, String> _doMatchedDanceIds() {
    final batch = _batch;
    if (batch == null) return const {};
    final result = <DanceOrganiserDanceKey, String>{};
    for (var i = 0; i < batch.records.length && i < _choices.length; i++) {
      if (_committed.contains(i) || _choices[i].kind != _ActionKind.skip) {
        continue;
      }
      final record = batch.records[i];
      // The one candidate, when it is confident (title and an author) or,
      // since a Dance Organiser dance often names no author, when its title
      // is the row's under dedupe's own title keys. Two candidates are never
      // guessed between.
      final candidates = record.verdict.candidates;
      final only = candidates.length == 1 ? candidates.single : null;
      final existingTitle = only == null ? null : _titlesById[only.danceId];
      // The title alone only when the row names no author to compare: a row
      // that names one is linked only through a confident (same author)
      // candidate, so another choreographer's dance of the same name never
      // gains this file's calling history.
      final sameTitle =
          record.draft.authorNames.isEmpty &&
          existingTitle != null &&
          dedupeTitleKeys(
            existingTitle,
          ).intersection(dedupeTitleKeys(record.draft.dance.title)).isNotEmpty;
      final target = record.verdict.kind == DedupeKind.reimport
          ? record.verdict.targetDanceId
          : only != null && (only.confident || sameTitle)
          ? only.danceId
          : null;
      final who = danceOrganiserIdentityOf(record.draft.raw);
      if (target == null || who == null) continue;
      result[DanceOrganiserDanceKey(who.title, who.format, who.style)] = target;
    }
    return result;
  }

  /// The caller's local calendar date, as the UTC midnight a program's event
  /// date is stored at: an imported event before it is Performed (#2807).
  static DateTime _localToday() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  /// What a Dance Organiser file's events will become, for the review's
  /// events card: how many programs, how many Performed, and which venues
  /// will be created or matched. Built with no dance links, which do not
  /// change these counts. Null when the file has no events.
  Future<_DanceOrganiserEventsPreview?> _previewDanceOrganiserEvents(
    DanceOrganiserDatabase? database, {
    required bool venueRecords,
    required String locale,
  }) async {
    final rows = database?.events ?? const [];
    if (rows.isEmpty) return null;
    final existing = venueRecords ? await _repos.venues.listAll() : null;
    // Built off the UI isolate: a large file takes over a second.
    final summary = await summariseDanceOrganiserEvents(
      rows,
      existingVenues: existing,
      today: _localToday(),
      locale: locale,
      now: DateTime.now().toUtc(),
    );
    if (existing == null) {
      return _DanceOrganiserEventsPreview(
        events: summary.events,
        performed: summary.performed,
        venueRecords: false,
      );
    }
    // With the town, so two halls of one name read as two.
    String named(Venue v) =>
        (v.city ?? '').isEmpty ? v.name : '${v.name} (${v.city})';
    final names = {for (final v in existing) v.id: named(v)};
    return _DanceOrganiserEventsPreview(
      events: summary.events,
      performed: summary.performed,
      venueRecords: true,
      newVenues: [for (final v in summary.newVenues) named(v)],
      matchedVenues: [for (final id in summary.matchedVenueIds) ?names[id]]
        ..sort(),
    );
  }

  /// The review's events card (#2807): what the file's events become, the
  /// venues they create or match, and the choice to leave them out.
  Widget _buildDanceOrganiserEvents(
    BuildContext context,
    _DanceOrganiserEventsPreview preview,
  ) {
    final l10n = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    String list(List<String> names) => names.join(', ');
    return Card(
      key: const ValueKey('do-events'),
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.importDanceOrganiserEventsTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            CheckboxListTile(
              key: const ValueKey('do-events-import'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _doImportEvents,
              title: Text(
                l10n.importDanceOrganiserEventsImport(preview.events),
              ),
              subtitle: Text(
                l10n.importDanceOrganiserEventsSummary(
                  preview.performed,
                  preview.events - preview.performed,
                ),
              ),
              onChanged: (v) => setState(() => _doImportEvents = v ?? false),
            ),
            if (_doImportEvents) ...[
              if (!preview.venueRecords)
                Text(
                  l10n.importDanceOrganiserVenuesAsText,
                  key: const ValueKey('do-events-venues-as-text'),
                  style: small,
                )
              else ...[
                if (preview.newVenues.isNotEmpty)
                  Text(
                    l10n.importDanceOrganiserVenuesNew(
                      preview.newVenues.length,
                      list(preview.newVenues),
                    ),
                    key: const ValueKey('do-events-venues-new'),
                    style: small,
                  ),
                if (preview.matchedVenues.isNotEmpty)
                  Text(
                    l10n.importDanceOrganiserVenuesMatched(
                      preview.matchedVenues.length,
                      list(preview.matchedVenues),
                    ),
                    key: const ValueKey('do-events-venues-matched'),
                    style: small,
                  ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.importDanceOrganiserEventsNotes,
                key: const ValueKey('do-events-notes'),
                style: small,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Import and edit's commit of one spreadsheet row.
  Future<CsvImportSession> _commitCsvForEdit(
    ImportPipeline pipeline,
    ImportBatchResult rowBatch,
    CsvImportMapping mapping, {
    required DateTime now,
    required Map<int, DedupeResolution> resolutions,
    required List<String> defaultTagIds,
  }) async {
    final result =
        await CsvImporter(pipeline, _repos.tags, _repos.customFieldDefs).commit(
          rowBatch,
          mapping: mapping,
          now: now,
          newId: uuidV4,
          resolutions: resolutions,
          defaultTagIds: defaultTagIds,
        );
    return result;
  }

  /// The one-time notice that custom fields travel with the collection, as
  /// the custom fields screen shows it, when an import [created] a field: a
  /// spreadsheet's from a column, or a Dance Organiser import's level field
  /// (pre-release audit PRIV-04). A field the import reused, the caller's own
  /// or one it adopted, is not one it created.
  ///
  /// The dances are already written when it runs, so a failure to read or set
  /// the notice's latch is logged and never reported as a failed import.
  Future<void> _noticeCreatedFields(bool created) async {
    if (!created || !mounted) return;
    try {
      await showCustomFieldSharingNoticeOnce(context, _repos.settings);
    } on Object catch (e, stackTrace) {
      logCaughtError(
        e,
        stackTrace,
        source: 'import_review_screen._noticeCreatedFields',
      );
    }
  }

  /// Records the commit's progress for the committing view. Ignored once the
  /// screen has gone, or has left the committing phase.
  /// An empty batch's `0 / 0` is ignored: it has no count to show.
  void _onCommitProgress(int done, int total) {
    if (!mounted || _phase != _Phase.committing || total == 0) return;
    setState(() => _commitProgress = (done, total));
  }

  Future<void> _commit() async {
    if (_phase == _Phase.committing) return;
    final (commitBatch, resolutions, skipped, actedRowIndices) =
        _buildCommitBatch();
    // Read before the phase changes: a shared bundle commits through the
    // archive importer, which reports no progress, so it uses the indeterminate
    // spinner with the shared-saving status.
    final sharedBundle = _effectiveSharedBundle;
    widget.onCommitStateChanged?.call(true);
    // Once: another import can have started by the time this one's lines are read.
    var isOver = false;
    void sayOver() {
      if (isOver) return;
      isOver = true;
      widget.onCommitStateChanged?.call(false);
    }

    setState(() {
      // Determinate from the first frame: `0 / total` until the first record
      // lands, instead of a spinner that only turns into a count later.
      // A batch with no dances (a Dance Organiser file's events alone, or a
      // `.USR` re-import of its sets alone) has no count to show either.
      _commitProgress = sharedBundle == null && commitBatch.records.isNotEmpty
          ? (0, commitBatch.records.length)
          : null;
      _phase = _Phase.committing;
    });
    final pipeline = ImportPipeline(
      _repos.dances,
      _repos.choreographers,
      difficultyLevels: _repos.difficultyLevels,
    );
    // Commit/undo routing is gated on the concrete adapter type — NOT on
    // `_isByteSource` — so only the sources that carry programs (a Caller's
    // Companion `.USR`, a Dance Organiser database's events, a shared bundle)
    // persist/undo them. A hypothetical future dance-only byte source would
    // fall through to the shared dance path and never touch programs.
    //
    // A file of the caller's own (ADR-015 §8, question 2). A dance shared from
    // this app isn't asked about: its lines are another's, or were asked about
    // when they were typed.
    Future<void> Function()? unreadLines(ImportSession session) =>
        unreadLinesStepFor(
          context,
          repos: _repos,
          batch: commitBatch,
          session: session,
        );
    try {
      final publishedEntry = _publishedEntry;
      final publishedBytes = _publishedArchiveBytes;
      if (publishedEntry != null && publishedBytes != null) {
        widget.publishedCollectionService!.verifyArchiveBytes(
          publishedEntry,
          publishedBytes,
        );
      }
      final adapter = _selected.adapterFactory();
      if (sharedBundle != null) {
        // Share target (issue #432): commit dances + programs + venues through
        // the archive importer, then show the result with an Undo that reverts
        // exactly this batch. Routed first and gated on the pre-validated
        // bundle, never on the adapter type.
        await _commitSharedBundle(
          pipeline,
          sharedBundle,
          commitBatch,
          resolutions,
          skipped,
        );
      } else if (adapter is CallersCompanionUsrAdapter) {
        final importer = CallersCompanionUsrImporter(
          pipeline,
          _repos.programs,
          _repos.venues,
          _repos.customFieldDefs,
          publishedSources: _repos.publishedSources,
          difficultyLevels: _repos.difficultyLevels,
          runWork: importWorkRunner,
        );
        // Read up front: a BuildContext must not be used across an async gap,
        // and the commit below is one.
        final venueEntityMode = VenueEntityModeScope.of(context);
        // The archive planning read. Commit reaches this step only after a
        // successful plan, which sets it and releases the file's bytes, so the
        // file is not available to decode again — and needs no decoding.
        final archive = _usrArchive;
        if (archive == null) {
          throw StateError('Committing a .USR import that was never planned.');
        }
        final result = await importer.commit(
          commitBatch,
          archive,
          now: DateTime.now().toUtc(),
          venueEntityMode: venueEntityMode,
          newId: uuidV4,
          newSlotId: uuidV4,
          resolutions: resolutions,
          existingDanceIdByExternalId: _slotDanceIdsOutsideCommit(),
          defaultTagIds: await resolveDefaultImportTagIds(_repos),
          onProgress: _onCommitProgress,
          earlierDanceIds: Map.of(_editCommittedCcDanceIds),
          earlierReimportedCcIds: Set.of(_editReimportedCcDanceIds),
          // The commit batch holds only the rows acted on; a Skip row's slot
          // still shows its title (#1976).
          danceTitleByCcRowId: {
            for (final plan in _batch!.records)
              ?plan.draft.raw.externalId: plan.draft.dance.title,
          },
        );
        if (!mounted) return;
        setState(() => _phase = _Phase.review);
        final offerLines = unreadLines(result.danceSession);
        final kept = await _showResult(
          batch: commitBatch,
          session: result.danceSession,
          skipped: skipped,
          onUndo: () => importer.undo(result),
          programOutcome: (
            programs: result.programs,
            updated: result.updatedProgramCount,
            issues: result.programIssues,
          ),
          extraNotes: result.relatedDanceLinkIssues,
        );
        if (!mounted) return;
        // Opt-in, previewed step (#562): offer to seed figure shorthands from
        // the file's InsertCall call buttons. Runs after the result dialog so
        // it never blocks the dance/program import; declining seeds nothing.
        // Then its glossary terms (#1023, maintainer decision 7), as opt-in.
        // Read from the tree now: Done on the result dialog can unmount this
        // screen while the shorthand step is open (#1819).
        final offerTerms = _termsStep(archive);
        await _maybeSeedShorthands(archive);
        // A failure here never undoes the import above: it is logged.
        try {
          await offerTerms?.call();
        } on Object catch (e, stackTrace) {
          logCaughtError(
            e,
            stackTrace,
            source: 'import_review_screen._maybeAddTerms',
          );
        }
        if (kept && offerLines != null) {
          sayOver();
          await offerLines();
        }
      } else if (adapter is CsvAdapter) {
        final importer = CsvImporter(
          pipeline,
          _repos.tags,
          _repos.customFieldDefs,
        );
        final mapping = _csvMapping;
        if (mapping == null) {
          throw StateError('Committing a spreadsheet that was never mapped.');
        }
        final result = await importer.commit(
          commitBatch,
          mapping: mapping,
          now: DateTime.now().toUtc(),
          newId: uuidV4,
          resolutions: resolutions,
          defaultTagIds: await resolveDefaultImportTagIds(_repos),
          onProgress: _onCommitProgress,
        );
        if (!mounted) return;
        setState(() => _phase = _Phase.review);
        await _noticeCreatedFields(result.createdFieldIds.isNotEmpty);
        if (!mounted) return;
        final offerLines = unreadLines(result.session);
        final kept = await _showResult(
          batch: commitBatch,
          session: result.session,
          skipped: skipped,
          onUndo: () => importer.undo(result),
        );
        if (kept && offerLines != null) {
          sayOver();
          await offerLines();
        }
      } else if (adapter is DanceOrganiserAdapter) {
        final importer = _danceOrganiserImporter(pipeline);
        // Read up front: a BuildContext must not be used across an async gap.
        final venueRecords = VenueEntityModeScope.of(context);
        final locale = payLocaleTag(Localizations.localeOf(context));
        final labels = _danceOrganiserLabels(AppLocalizations.of(context));
        final eventRows = _doDatabase?.events ?? const [];
        final result = await importer.commit(
          commitBatch,
          now: DateTime.now().toUtc(),
          newId: uuidV4,
          resolutions: resolutions,
          defaultTagIds: await resolveDefaultImportTagIds(_repos),
          onProgress: _onCommitProgress,
          events: _doImportEvents && eventRows.isNotEmpty
              ? DanceOrganiserEvents(
                  rows: eventRows,
                  today: _localToday(),
                  locale: locale,
                  venueRecords: venueRecords,
                  earlierDanceIds: Map.of(_editCommittedDoDanceIds),
                  matchedDanceIds: _doMatchedDanceIds(),
                  sourceDanceKeys: {
                    for (final record in _batch!.records)
                      if (danceOrganiserIdentityOf(record.draft.raw)
                          case final who?)
                        DanceOrganiserDanceKey(
                          who.title,
                          who.format,
                          who.style,
                        ),
                  },
                  labels: labels,
                )
              : null,
        );
        if (!mounted) return;
        setState(() => _phase = _Phase.review);
        await _noticeCreatedFields(result.createdFieldId != null);
        if (!mounted) return;
        final offerLines = unreadLines(result.session);
        final kept = await _showResult(
          batch: commitBatch,
          session: result.session,
          skipped: skipped,
          onUndo: () => importer.undo(result),
          programOutcome: result.programs.isEmpty
              ? null
              : (
                  programs: result.programs,
                  updated: 0,
                  issues: result.programIssues,
                ),
        );
        if (kept && offerLines != null) {
          sayOver();
          await offerLines();
        }
      } else if (adapter is PublishedCollectionAdapter) {
        final metadata = adapter.metadata;
        final importer = PublishedCollectionImporter(pipeline);
        final result = await importer.commit(
          commitBatch,
          metadata: metadata,
          now: DateTime.now().toUtc(),
          newId: uuidV4,
          resolutions: resolutions,
          defaultTagIds: await resolveDefaultImportTagIds(_repos),
          onProgress: _onCommitProgress,
        );
        try {
          await _repos.collectionImports.record(result.event);
        } catch (_) {
          // diagnostics: silent — the outer commit handler presents a safe
          // localized error after compensating the imported batch.
          // The event is part of the published import's all-or-nothing
          // contract. Remove the just-committed dances before surfacing the
          // failure so an event-less import cannot remain.
          await pipeline.undo(result.session);
          rethrow;
        }
        _publishedImportEvents = null;
        _publishedHeldCounts = null;
        if (!mounted) return;
        setState(() => _phase = _Phase.review);
        await _showResult(
          batch: commitBatch,
          session: result.session,
          skipped: skipped,
          onUndo: () => pipeline.undo(result.session),
        );
      } else {
        final session = await pipeline.commit(
          commitBatch,
          now: DateTime.now().toUtc(),
          newId: uuidV4,
          resolutions: resolutions,
          // A program title list's ambiguous lines reach here too, and their
          // dances are created for program slots, which keep no default tags
          // (settings.md, "Import defaults"; #1476). Every other route through
          // this screen tags the dances it creates, the shared-bundle branch
          // included (INTAKE-6).
          defaultTagIds: widget.programAmbiguousImport != null
              ? const []
              : await resolveDefaultImportTagIds(_repos),
          onProgress: _onCommitProgress,
        );
        if (!mounted) return;
        // Leave the progress phase before showing the (awaited) result dialog so
        // no indeterminate spinner animates behind it.
        setState(() => _phase = _Phase.review);
        await _showResult(
          batch: commitBatch,
          session: session,
          skipped: skipped,
          onUndo: () => pipeline.undo(session),
          programResults: _programCommitResults(session, actedRowIndices),
        );
      }
    } catch (e, stackTrace) {
      if (!mounted) return;
      if (kDebugMode) {
        debugPrint('Import commit failed: $e\n$stackTrace');
      }
      logCaughtError(e, stackTrace, source: 'import_review_screen._commit');
      setState(() => _phase = _Phase.review);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('import-commit-error'),
          content: Text(AppLocalizations.of(context).importReviewImportError),
        ),
      );
    } finally {
      sayOver();
    }
  }

  /// Maps a just-committed [session]'s successful records back to
  /// [ProgramAmbiguousLine.originalLineIndex] (issue #943), for
  /// [ImportReviewScreen.onProgramCommitted]. `null` when this review was not
  /// seeded from a [ImportReviewScreen.programAmbiguousImport] — distinct from
  /// an empty map, which would mean a program seed where nothing committed.
  Map<int, String>? _programCommitResults(
    ImportSession session,
    List<int> actedRowIndices,
  ) {
    if (_programLineOfRow.isEmpty ||
        !_programLineOfRow.any((line) => line != null)) {
      return null;
    }
    final results = <int, String>{};
    for (var j = 0; j < session.records.length; j++) {
      final record = session.records[j];
      if (!record.succeeded || record.danceId == null) continue;
      final rowIndex = actedRowIndices[j];
      if (rowIndex >= _programLineOfRow.length) continue;
      final lineIndex = _programLineOfRow[rowIndex];
      if (lineIndex == null) continue;
      results[lineIndex] = record.danceId!;
    }
    return results;
  }

  /// Opt-in, previewed shorthand seeding from a Caller's Companion file's
  /// `InsertCall` call buttons (issue #562).
  ///
  /// Builds the parseable shorthand candidates from [archive], splits them
  /// against the user's existing shorthands (conflicts are surfaced, never
  /// overwritten), and — only when there is something to offer — pushes the
  /// preview step. The user picks which to seed (and, for buttons with a
  /// distinct alternate call, primary vs. alternate); each accepted candidate is
  /// `upsert`ed. Declining seeds nothing, and because conflicts are skipped a
  /// re-import of the same file adds no duplicates.
  ///
  /// Saving does not depend on this screen still being mounted: Done on the
  /// result dialog pops the route before the seed step is answered.
  Future<void> _maybeSeedShorthands(CcUsrArchive archive) async {
    final controller = ShorthandMappingsScope.maybeOf(context);
    if (controller == null) return;

    final candidates = buildInsertCallShorthandCandidates(
      archive.insertCalls,
      taxonomy: contraTaxonomy,
    );
    if (candidates.isEmpty) return;

    // Every shorthand of either kind takes its token (#709).
    final partition = partitionInsertCallCandidates(
      candidates,
      controller.takenTokens,
    );
    // Nothing addable: every candidate already exists. Surfacing a screen with
    // only skipped rows would be noise, so stay silent (the tokens are already
    // defined — re-import idempotency needs no user action).
    if (partition.seedable.isEmpty) return;

    // Shorthands are read with contra's vocabulary (ADR-006 plan, W6).
    final dialect = ActiveDialectScope.contraOf(context);
    // Captured before the awaits: Done on the result dialog has already popped
    // this screen's route, so it can unmount while the seed step is open. The
    // controller and messenger are app-scoped and outlive it (#1819).
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    final chosen = await Navigator.of(context).push<List<ShorthandMapping>>(
      MaterialPageRoute(
        builder: (_) => ImportShorthandSeedScreen(
          seedable: partition.seedable,
          conflicting: partition.conflicting,
          dialect: dialect,
          unreadableCount: countUnreadableInsertCalls(
            archive.insertCalls,
            taxonomy: contraTaxonomy,
          ),
          freeSlots: maxShorthandMappings - controller.mappings.length,
        ),
      ),
    );
    if (chosen == null || chosen.isEmpty) return;

    final outcome = await seedShorthandMappings(controller, chosen);
    final seeded = outcome.added.length;
    final skipped = outcome.skippedAtCap;
    if (seeded == 0 && skipped == 0) return;
    // One message: when the cap cut the seeding short, the user chose these
    // seeds, so the count that was not added rides with the count that was.
    final lines = [
      if (seeded > 0) l10n.importShorthandSeedComplete(seeded),
      if (skipped > 0)
        l10n.importShorthandSeedLimitSkipped(skipped, maxShorthandMappings),
    ];
    final key = ValueKey(
      skipped > 0 ? 'shorthand-seed-limit-reached' : 'shorthand-seed-complete',
    );
    if (seeded == 0) {
      messenger.showSnackBar(
        SnackBar(key: key, content: Text(lines.join('\n'))),
      );
      return;
    }
    // Undo, like the glossary-terms and shared-figures steps (INTAKE-16).
    showUndoSnackBar(
      messenger,
      key: key,
      message: lines.join('\n'),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      onUndo: () => undoShorthandSeed(controller, outcome.added),
      accessibleNavigation: accessibleNavigation,
    );
  }

  /// Offers a Caller's Companion file's own glossary terms for the user's
  /// Glossary ([ImportCcTermsScreen], #1023, maintainer decision 7), then adds
  /// those chosen ([applyCcTermImport]) and says so, with an Undo. Only while
  /// the Glossary is shown: terms need nothing else (maintainer decision 9).
  ///
  /// It runs after the result dialog and the shorthand step, and Done on the
  /// result dialog pops this screen's route (#1819): so everything it needs
  /// from the tree is read here, when it is built, and the step returned runs
  /// without this screen. Null when there is nothing to offer.
  Future<void> Function()? _termsStep(CcUsrArchive archive) {
    if (archive.terms.isEmpty || !mounted || !ShowGlossaryScope.of(context)) {
      return null;
    }
    final repos = _repos;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    // Terms are glossary entries, still contra's (ADR-006 plan, W5).
    final dialect = ActiveDialectScope.contraOf(context);
    final dialects = [
      dialect,
      ...?DialectLibraryScope.maybeOf(context)?.allCustomDialects,
    ];
    final shorthands = ShorthandMappingsScope.maybeOf(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    return () => _addTerms(
      archive.terms,
      repos: repos,
      navigator: navigator,
      messenger: messenger,
      l10n: l10n,
      dialect: dialect,
      dialects: dialects,
      shorthands: shorthands,
      accessibleNavigation: accessibleNavigation,
    );
  }

  Future<void> _addTerms(
    List<CcTerm> terms, {
    required CompendiumRepositories repos,
    required NavigatorState navigator,
    required ScaffoldMessengerState messenger,
    required AppLocalizations l10n,
    required Dialect dialect,
    required List<Dialect> dialects,
    required ShorthandMappingsController? shorthands,
    required bool accessibleNavigation,
  }) async {
    // As the glossary stores it: canonical, and composed (NFC), whatever form
    // the file writes it in, so every comparison below, and the screen's,
    // sees a name or text as it would be kept.
    String stored(String text) =>
        normalizeShareableText(canonicalizeGlossaryText(text.trim(), dialect));
    // Read now, after the dances and shorthands were written: a shorthand
    // just seeded takes its name too.
    final entries = await repos.userGlossary.listAll();
    final names = [for (final entry in entries) entry.name];
    // A term already in the Glossary as this file has it (an earlier import
    // of the same file: its name, definition and source) is not offered
    // again; nothing is shown when every term is. The definition is compared
    // too, so a term of the user's own that shares a name, and like a CC row
    // has no source, is not taken for this file's: that row is offered, as
    // taken, to be left out or renamed. Each is compared composed (NFC), as
    // the glossary stores it.
    bool alreadyHere(CcTerm term) => entries.any(
      (entry) =>
          entry.kind == UserGlossaryEntryKind.term &&
          normalizeGlossaryName(entry.name) ==
              normalizeGlossaryName(stored(term.name)) &&
          entry.definition == stored(term.definition ?? '') &&
          glossaryTermSource(entry.payload) ==
              switch (term.source) {
                final source? => normalizeShareableText(source),
                null => null,
              },
    );
    final offered = [
      for (final term in terms)
        if (!alreadyHere(term)) term,
    ];
    if (offered.isEmpty) return;
    final tokens = shorthands?.takenTokens ?? const <String>{};
    // Compared as stored, as the editor compares a name it is about to save.
    bool nameTaken(String name) => glossaryNameCollisions(
      stored(name),
      taxonomy: contraTaxonomy,
      dialects: dialects,
      shorthandTokens: tokens,
      userEntryNames: names,
    ).isNotEmpty;
    final chosen = await navigator.push<List<CcTermDraft>>(
      MaterialPageRoute(
        builder: (_) => ImportCcTermsScreen(
          terms: offered,
          nameTaken: nameTaken,
          stored: stored,
        ),
      ),
    );
    if (chosen == null || chosen.isEmpty) return;
    final applied = await applyCcTermImport(
      repos.userGlossary,
      chosen,
      dialect: dialect,
      newId: uuidV4,
      now: DateTime.now().toUtc(),
    );
    // One message, the failures with the count added: a second would wait
    // behind the first.
    final failed = applied.failed > 0
        ? l10n.importCcTermsFailed(applied.failed)
        : null;
    if (applied.addedIds.isNotEmpty) {
      showUndoSnackBar(
        messenger,
        key: const ValueKey('cc-term-import-complete'),
        message: [
          l10n.importCcTermsAdded(applied.addedIds.length),
          ?failed,
        ].join(' '),
        undoLabel: l10n.commonUndo,
        undoFailedMessage: l10n.commonUndoFailed,
        onUndo: applied.undo,
        accessibleNavigation: accessibleNavigation,
      );
    } else if (failed != null) {
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('cc-term-import-failed'),
          content: Text(failed),
        ),
      );
    }
  }

  /// Serializes a shared archive writer with the live sync coordinator. The
  /// coordinator must remain stopped until the writer has finished clearing
  /// conclusions and rerunning restore bookkeeping.
  Future<T> _runSyncWriterLifecycle<T>({
    required Future<T> Function() operation,
    SyncWriterCallback? runWrite,
  }) => runWrite?.call(operation) ?? operation();

  /// Commits a validated shared [bundle] (issue #432): dances + their author
  /// choreographers + programs + venues, via [CompendiumArchiveImporter] — the
  /// same commit engine the receive-side share path has always used — then
  /// shows the same result summary as every other import ([_showResult]),
  /// with its Undo (INTAKE-6). The dances it creates get the default import
  /// tags, as on the other routes through this screen. Any failure propagates
  /// to [_commit]'s catch (which surfaces the generic commit-error snackbar and
  /// writes nothing further), keeping intake fail-closed on malformed/hostile
  /// input.
  Future<void> _commitSharedBundle(
    ImportPipeline pipeline,
    SharedBundleImport bundle,
    ImportBatchResult commitBatch,
    Map<int, DedupeResolution> resolutions,
    int skipped,
  ) async {
    final importer = _archiveImporter(pipeline);
    final lifecycle = SyncWriterLifecycleScope.maybeOf(context);
    final defaultTagIds = await resolveDefaultImportTagIds(_repos);
    final result = await _runSyncWriterLifecycle(
      runWrite: lifecycle?.runWrite,
      operation: () => importer.commit(
        commitBatch,
        bundle.archive,
        now: DateTime.now().toUtc(),
        newId: uuidV4,
        newSlotId: uuidV4,
        resolutions: resolutions,
        existingDanceIdByExternalId: _slotDanceIdsOutsideCommit(),
        defaultTagIds: defaultTagIds,
      ),
    );
    if (!mounted) return;
    setState(() => _phase = _Phase.review);
    AppliedUserFigureImport? figures;
    try {
      figures = await _maybeAddSharedFigures(
        bundle.archive,
        result,
        lifecycle?.runWrite,
      );
    } on Object catch (e, stackTrace) {
      // The dances are in: a failure offering the figures must not cost the
      // user the result below and its Undo, nor read as a failed import.
      logCaughtError(
        e,
        stackTrace,
        source: 'import_review_screen._maybeAddSharedFigures',
      );
    }
    if (!mounted) return;
    // Each step is undone once: a retry after a failed Undo resumes where it
    // failed, so a failure in the figures step does not skip them.
    var figuresUndone = figures == null;
    await _showResult(
      batch: commitBatch,
      session: result.danceSession,
      skipped: skipped,
      onUndo: () async {
        if (result.isUndone && figuresUndone) return;
        await _runSyncWriterLifecycle(
          runWrite: lifecycle?.runWrite,
          operation: () async {
            if (!result.isUndone) await importer.undo(result);
            // After the import's own undo, which restores the dances it
            // pointed at a copy.
            if (!figuresUndone) {
              await figures!.undo(_repos);
              figuresUndone = true;
            }
          },
        );
      },
      // A file without programs reads like a dance-only import.
      programOutcome: bundle.archive.programs.isEmpty
          ? null
          : (
              programs: result.programs,
              // A shared file never updates a program in place: a program the
              // caller already has arrives as a new copy beside theirs (F6).
              updated: 0,
              issues: result.programIssues,
            ),
      // Where a custom field that differs from the caller's went (INTAKE-2),
      // as the review said before the import.
      extraNotes: result.metadata?.issues ?? const [],
      figuresAdded: figures?.count ?? 0,
      figuresFailed: figures?.failed ?? 0,
    );
  }

  /// The importer a shared bundle plans its metadata notes with and commits
  /// through, over [pipeline] and this screen's repositories.
  CompendiumArchiveImporter _archiveImporter(ImportPipeline pipeline) =>
      CompendiumArchiveImporter(
        pipeline,
        _repos.programs,
        _repos.venues,
        repositories: _repos,
        tags: _repos.tags,
        sources: _repos.publishedSources,
        customFields: _repos.customFieldDefs,
        difficultyLevels: _repos.difficultyLevels,
      );

  /// Offers the figures of the sender's own that a shared file carries
  /// (#1023, maintainer decision 3; plan C12), once its dances are in, and
  /// applies what the user chooses. Nothing is offered while Custom Figures
  /// is off (maintainer decision 9), or when every figure is already here
  /// as it came; the dances read either way, each use as the line it was
  /// shared with. Returns what was applied, for the count and the Undo.
  Future<AppliedUserFigureImport?> _maybeAddSharedFigures(
    CompendiumArchive archive,
    CompendiumArchiveImportResult result,
    SyncWriterCallback? runWrite,
  ) async {
    if (archive.userFigures.isEmpty || !customFiguresShown(context)) {
      return null;
    }
    final live = await _repos.userGlossary.listAll();
    final liveIds = {for (final entry in live) entry.id};
    final items = planUserFigureImport(
      archive.userFigures,
      entries: live,
      deletedIds: {
        for (final entry in await _repos.userGlossary.listAll(
          includeDeleted: true,
        ))
          if (!liveIds.contains(entry.id)) entry.id,
      },
    );
    if (items.every((item) => item.kind == UserFigureImportKind.same)) {
      return null;
    }
    if (!mounted) return null;
    // As the Glossary checks them: the user's own dialects, and each
    // figure's own form's active dialect (#2294).
    final byForm = ActiveDialectScope.maybeOf(context);
    final tokens = ShorthandMappingsScope.tokensOf(context);
    final nameTaken = importedFiguresWithTakenNames(
      items,
      live: live,
      dialects: [...?DialectLibraryScope.maybeOf(context)?.allCustomDialects],
      dialectsFor: (payload) => [
        ?byForm?.forForm(glossaryEntryDanceForm(payload)),
      ],
      shorthandTokens: tokens,
    );
    final choices = await Navigator.of(context).push<UserFigureImportChoices>(
      MaterialPageRoute(
        builder: (_) =>
            ImportUserFiguresScreen(items: items, nameTaken: nameTaken),
      ),
    );
    if (choices == null || choices.isEmpty || !mounted) return null;
    return _runSyncWriterLifecycle(
      runWrite: runWrite,
      operation: () => applyUserFigureImport(
        _repos,
        items,
        choices,
        importedDanceIds: [
          ...result.danceSession.insertedDanceIds,
          for (final dance in result.danceSession.updatedDancePriorStates)
            dance.id,
        ],
        newId: uuidV4,
        now: DateTime.now().toUtc(),
      ),
    );
  }

  /// Shows the summary of a committed import, with Undo until Done: what each
  /// dance row did, what failed, and the notes the commit raised, such as a
  /// related-dance link it left out ([ImportSession.issues], plus
  /// [extraNotes]). [programOutcome] is set for an import that carries
  /// programs (a Caller's Companion `.USR` or a shared file with programs),
  /// and adds what it did with them; then Undo says it removes them too.
  /// [figuresAdded] and [figuresFailed] report the shared-figures step.
  /// Completes with whether the import was kept, not undone.
  Future<bool> _showResult({
    required ImportBatchResult batch,
    required ImportSession session,
    required int skipped,
    required Future<void> Function() onUndo,
    _ProgramOutcome? programOutcome,
    List<ImportIssue> extraNotes = const [],
    int figuresAdded = 0,
    int figuresFailed = 0,
    Map<int, String>? programResults,
  }) async {
    final l10n = AppLocalizations.of(context);
    var created = 0, reimported = 0, linked = 0, duplicated = 0, varied = 0;
    final errors = <ImportError>[];
    for (final r in session.records) {
      if (!r.succeeded) {
        if (r.error != null) errors.add(r.error!);
        continue;
      }
      switch (r.action) {
        case CommitAction.create:
          created++;
        case CommitAction.reimport:
          reimported++;
        case CommitAction.link:
          linked++;
        case CommitAction.duplicate:
          duplicated++;
        case CommitAction.variation:
          varied++;
        case CommitAction.skip:
          break;
      }
    }
    // A dance-only import leaves [programOutcome] null, and the dialog stays
    // dance-only.
    final programs = programOutcome?.programs ?? const [];
    final programNames = [
      for (final p in programs)
        (p.title.trim().isEmpty
            ? l10n.importReviewUntitledProgram
            : p.title.trim()),
    ];
    final programIssues = programOutcome?.issues ?? const [];
    final notes = [...session.issues, ...extraNotes];
    final unreadableEntries = unreadableEntryCountOf(
      _batch?.warnings ?? const [],
    );
    var undone = false;
    var undoing = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('import-result-dialog'),
        title: Text(l10n.importReviewComplete),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _summaryLine('Created', l10n.importReviewSummaryCreated(created)),
              _summaryLine(
                'Re-imported',
                l10n.importReviewSummaryReimported(reimported),
              ),
              _summaryLine('Linked', l10n.importReviewSummaryLinked(linked)),
              _summaryLine(
                'Duplicated',
                l10n.importReviewSummaryDuplicated(duplicated),
              ),
              _summaryLine(
                'Variation',
                l10n.importReviewSummaryVariation(varied),
              ),
              _summaryLine('Skipped', l10n.importReviewSummarySkipped(skipped)),
              // Entries the file could not be read, counted apart from the
              // rows the caller chose to skip (#3119).
              if (unreadableEntries > 0)
                _summaryLine(
                  'Unreadable',
                  l10n.importReviewSummaryUnreadable(unreadableEntries),
                ),
              // A pasted title list's non-importable answers would otherwise be
              // lost with the review screen when it auto-dismisses after a
              // commit — and "which of these do I already have?" is worth
              // keeping (issue #823). Null for every other source.
              if (_titleList != null) ...[
                const SizedBox(height: 8),
                _summaryLine(
                  'AlreadyOwned',
                  l10n.importReviewSummaryAlreadyOwned(
                    _titleList!.countIn(TitleListGroup.alreadyInCollection),
                  ),
                ),
                _summaryLine(
                  'NotFound',
                  l10n.importReviewSummaryNotFound(
                    _titleList!.countIn(TitleListGroup.notFound),
                  ),
                ),
              ],
              if (figuresAdded > 0)
                _summaryLine(
                  'Figures',
                  l10n.importReviewSummaryFigures(figuresAdded),
                ),
              if (figuresFailed > 0)
                Text(
                  l10n.importUserFiguresFailed(figuresFailed),
                  key: const ValueKey('shared-import-figures-failed'),
                ),
              if (programOutcome != null) ...[
                const SizedBox(height: 8),
                _summaryLine(
                  'Programs',
                  l10n.importReviewSummaryPrograms(programs.length),
                ),
                if (programOutcome.updated > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(
                      l10n.importReviewProgramsUpdated(programOutcome.updated),
                      key: const ValueKey('import-programs-updated'),
                    ),
                  ),
                if (programNames.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Column(
                      key: const ValueKey('import-program-names'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final name in programNames) Text('• $name'),
                      ],
                    ),
                  ),
                if (programIssues.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.importReviewProgramNotes(programIssues.length),
                    key: const ValueKey('import-program-notes'),
                    style: Theme.of(dialogContext).textTheme.labelLarge,
                  ),
                  for (final issue in programIssues)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xxs),
                      child: Text('• ${importIssueMessage(l10n, issue)}'),
                    ),
                ],
              ],
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.importReviewNotes(notes.length),
                  key: const ValueKey('import-notes'),
                  style: Theme.of(dialogContext).textTheme.labelLarge,
                ),
                for (final issue in notes)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text('• ${importIssueMessage(l10n, issue)}'),
                  ),
              ],
              if (errors.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.importReviewRecordsFailed(errors.length),
                  style: Theme.of(dialogContext).textTheme.labelLarge,
                ),
                for (final e in errors)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text('• ${importRecordErrorMessage(l10n, e)}'),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          // Disabled while the undo runs: the dialog stays up until it ends,
          // and a second tap would start a second undo of the same import.
          StatefulBuilder(
            builder: (context, setButtonState) => TextButton(
              key: const ValueKey('import-undo-button'),
              onPressed: undoing
                  ? null
                  : () async {
                      if (undoing) return;
                      setButtonState(() => undoing = true);
                      try {
                        await onUndo();
                      } on Object catch (e, stackTrace) {
                        // Said, and Undo offered again: the import may still
                        // be there, so Done must not be the only way out.
                        logCaughtError(
                          e,
                          stackTrace,
                          source: 'import_review_screen._showResult.undo',
                        );
                        if (!dialogContext.mounted) return;
                        setButtonState(() => undoing = false);
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(
                            key: const ValueKey('import-undo-failed'),
                            content: Text(l10n.commonUndoFailed),
                          ),
                        );
                        return;
                      }
                      undone = true;
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                    },
              child: Text(
                programOutcome != null
                    ? l10n.importReviewUndoWithPrograms
                    : l10n.commonUndo,
              ),
            ),
          ),
          FilledButton(
            key: const ValueKey('import-done-button'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.commonDone),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (!mounted) return !undone;
    // Lines of an import that is undone used nothing.
    if (!undone) markLessonsUsed(context, batch: batch, session: session);
    if (undone) {
      // Undo reverted the DB; refresh again and stay for another attempt. An
      // archive undo removes imported programs as well as dances; the program
      // views pick that up from their own streams (issue #768).
      setState(() => _phase = _Phase.review);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: const ValueKey('import-undone-snackbar'),
          content: Text(l10n.importReviewUndone),
        ),
      );
    } else {
      // Program-import fallback ambiguity (issue #943): report which lines
      // resolved before dismissing, so the caller can link those dances into
      // program slots. Never fired on an undone commit — nothing was kept.
      if (programResults != null) {
        widget.onProgramCommitted?.call(programResults, session);
      }
      // Embedded (onClose provided): dismiss via the shell — it has no route to
      // pop. Pushed (onClose null): pop this screen's route as before.
      final onClose = widget.onClose;
      if (onClose != null) {
        onClose();
      } else {
        Navigator.of(context).pop();
      }
    }
    return !undone;
  }

  /// Asks before the review is thrown away. True when the user chose to leave.
  /// Reuses [confirmDiscardChanges] with this screen's own wording.
  Future<bool> _confirmLeaveReview() async {
    final l10n = AppLocalizations.of(context);
    final choice = await confirmDiscardChanges(
      context,
      title: l10n.importReviewDiscardTitle,
      // Import and edit added its dances straight away, so leaving keeps
      // them (#3131); the question says so rather than implying otherwise.
      message: _committed.isEmpty
          ? l10n.importReviewDiscardBody
          : l10n.importReviewDiscardBodyImported(_committed.length),
      keepEditingLabel: l10n.importReviewKeepReviewing,
      dialogKey: const ValueKey('import-leave-dialog'),
    );
    return choice == DiscardChangesChoice.discard;
  }

  /// Whether leaving now would throw away a review: the review phase with
  /// something on it to decide. Mirrors the branches of [_buildReview] that
  /// show rows, a shared bundle's programs, a Dance Organiser file's events
  /// or a `.USR` file's sets; its error and "no dances" messages hold nothing
  /// to lose, so
  /// leaving them does not ask.
  bool get _hasReviewToLose {
    if (!widget.isActive || _phase != _Phase.review || _planError != null) {
      return false;
    }
    final batch = _batch;
    if (batch == null) return false;
    if (batch.records.isNotEmpty) return true;
    if (_titleList?.rows.isNotEmpty ?? false) return true;
    if ((_doEventsPreview?.events ?? 0) > 0) return true;
    if (_usrArchive?.sets.isNotEmpty ?? false) return true;
    return batch.errors.isEmpty &&
        (_effectiveSharedBundle?.archive.programs.isNotEmpty ?? false);
  }

  bool _askingToLeave = false;

  /// Whether leaving now would throw away text corrected from a photo
  /// ([_photoText]), which no file holds.
  bool get _hasPhotoTextToLose =>
      widget.isActive && _photoText != null && _phase != _Phase.committing;

  bool get _asksBeforeLeaving => _hasReviewToLose || _hasPhotoTextToLose;

  /// A second request while the question is up is refused, so it cannot stack a
  /// second dialog.
  @override
  Future<bool> confirmLeave() async {
    if (!_asksBeforeLeaving) return true;
    if (_askingToLeave) return false;
    _askingToLeave = true;
    final leave = _hasReviewToLose
        ? await _confirmLeaveReview()
        : await confirmDiscardChanges(context) == DiscardChangesChoice.discard;
    _askingToLeave = false;
    return leave;
  }

  /// Leaves once the user confirms discarding the review, or a photo's text
  /// ([_hasPhotoTextToLose]): through
  /// [ImportReviewScreen.onClose] when embedded (there is no route of its own
  /// to pop), otherwise by popping this route.
  Future<void> _leaveReview() async {
    if (!await confirmLeave() || !mounted) return;
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
    } else {
      Navigator.of(context).pop();
    }
  }

  /// The embedded Close button. It calls [ImportReviewScreen.onClose] directly,
  /// which `PopScope` does not intercept, so it asks for itself.
  Future<void> _closeEmbedded() async {
    final onClose = widget.onClose;
    if (onClose == null) return;
    if (_asksBeforeLeaving) {
      await _leaveReview();
    } else {
      onClose();
    }
  }

  Widget _summaryLine(String keyLabel, String text) =>
      Text(text, key: ValueKey('import-summary-$keyLabel'));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Block a user-initiated back/dismiss while a commit is in flight: leaving
    // mid-commit would let the write finish with the screen unmounted, stranding
    // freshly-imported data without its result and Undo (issue #432). The
    // imperative pop the post-commit flow performs is unaffected by PopScope.
    //
    // Leaving mid-review would throw away the planned list (and the choices
    // made on it) silently, so a user-initiated back asks first; see
    // [_confirmLeaveReview]. The earlier phases
    // ask only while they hold a photo's text ([_hasPhotoTextToLose]).
    return PopScope(
      canPop: _phase != _Phase.committing && !_asksBeforeLeaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _asksBeforeLeaving) unawaited(_leaveReview());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.importDances),
          key: const ValueKey('import-review-appbar'),
          leading: widget.onClose == null
              ? null
              : IconButton(
                  key: const ValueKey('import-close'),
                  tooltip: l10n.importReviewClose,
                  icon: const Icon(Icons.close),
                  // Disabled mid-commit to mirror the PopScope guard: the
                  // embedded Close invokes [widget.onClose] directly (not a
                  // route pop), which PopScope does not intercept, so a tap
                  // during [_Phase.committing] would unmount the screen while
                  // the write is in flight and strand the imported data without
                  // its Undo/refresh (issue #432).
                  onPressed: _phase == _Phase.committing
                      ? null
                      : _closeEmbedded,
                ),
        ),
        body: switch (_phase) {
          _Phase.input => _buildInput(context),
          _Phase.mapping => CsvMappingStep(
            text: _csvText!,
            fields: _csvFields,
            levels: _csvLevels,
            textDocument: _selected.kind == ImportSourceKind.textDocument,
            danceLevels: _textLevels,
            danceLevel: _textLevel,
            onDanceLevel: _rereadTextDocument,
            onContinue: (mapping) {
              _csvMapping = mapping;
              _plan();
            },
            onBack: () => setState(_resetToInput),
          ),
          _Phase.planning => _buildPlanning(context),
          _Phase.committing => _buildCommitting(context),
          _Phase.review => _buildReview(context),
        },
      ),
    );
  }

  /// The planning spinner. A pasted title list additionally shows how far
  /// through the batch it is and a Cancel, because it makes one online lookup
  /// per unmatched title — a bare indeterminate spinner would leave a long list
  /// looking hung with no way out. Nothing has been written at this point, so
  /// cancelling simply discards the partial work.
  ///
  /// A paste with **nothing to look up** — every title already in the collection
  /// or rejected by the per-line bounds — falls back to the generic spinner. It
  /// has no batch to report and nothing to cancel, so "Searching 0 of 0…" beside
  /// a Cancel button would be both meaningless and untrue.
  Widget _buildPlanning(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = _titleListProgress;
    if (progress == null) {
      return Center(
        key: const ValueKey('import-planning'),
        child: CircularProgressIndicator(value: _planProgress),
      );
    }
    final (done, total) = progress;
    return Center(
      key: const ValueKey('import-planning'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(value: done / total),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.importReviewTitleListProgress(done, total),
              key: const ValueKey('import-titles-progress'),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            key: const ValueKey('import-titles-cancel'),
            onPressed: _titleListCancelled
                ? null
                : () => setState(() => _titleListCancelled = true),
            child: Text(l10n.commonCancel),
          ),
        ],
      ),
    );
  }

  /// The committing view. Determinate (`n / total` with the spinner) while
  /// the commit's dances are written. Once they all are, what follows (a
  /// `.USR` file's sets, a Dance Organiser file's events) has no count and
  /// can be the slow part, so the spinner turns indeterminate over "Finishing
  /// the import…" rather than showing a finished count. Commits without
  /// progress callbacks show an indeterminate spinner with "Saving the shared
  /// collection…" for shared bundles, or "Finishing the import…" for Edit's
  /// single dance and batches with no dances. Counts and statuses are localized
  /// live regions.
  Widget _buildCommitting(BuildContext context) {
    final progress = _commitProgress;
    final l10n = AppLocalizations.of(context);
    if (progress == null) {
      return Center(
        key: const ValueKey('import-committing'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  _effectiveSharedBundle != null
                      ? l10n.sharedImportSaving
                      : l10n.importReviewCommitFinishing,
                  key: const ValueKey('import-commit-status'),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final (done, total) = progress;
    final finishing = done >= total;
    return Center(
      key: const ValueKey('import-committing'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(value: finishing ? null : done / total),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(
              finishing
                  ? l10n.importReviewCommitFinishing
                  : l10n.importReviewCommitProgress(done, total),
              key: ValueKey(
                finishing
                    ? 'import-commit-finishing'
                    : 'import-commit-progress',
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A button that reads a dance code from [source], with a spinner while
  /// it does.
  Widget _codeButton(
    _CodeSource source, {
    required Key key,
    required IconData icon,
    required String label,
    required bool busy,
  }) => OutlinedButton.icon(
    key: key,
    onPressed: busy ? null : () => _readDanceCode(source),
    icon: _codeSource == source
        ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon),
    label: Text(label),
  );

  /// The **From a photo of text…** button, or null where the device can't
  /// read a picture's text.
  Widget? _photoTextButton(BuildContext context, {required bool busy}) {
    final source = _photoTextSource;
    if (source == null || TextRecognitionScope.of(context) == null) return null;
    return OutlinedButton.icon(
      key: const ValueKey('import-photo-text'),
      onPressed: busy ? null : () => _importPhotoText(source),
      icon: const Icon(Icons.document_scanner_outlined),
      label: Text(AppLocalizations.of(context).importPhotoText),
    );
  }

  /// The summary a chosen file gets in place of its text (#3131), with the
  /// Restore dialog's content: the file's name (its kind when the picker gave
  /// none), its kind and size, how many dances it holds when that could be
  /// counted, and Clear. [title] replaces the kind as the heading when there is
  /// no name.
  Widget _buildChosenFile(
    BuildContext context, {
    required String keyName,
    required String? name,
    String? title,
    required int sizeBytes,
    ({int dances, int programs})? counts,
    required VoidCallback? onClear,
  }) {
    final l10n = AppLocalizations.of(context);
    final kind = l10n.importReviewChosenFileKind(
      chosenImportFileKindKey(
        name,
        _selected.kind,
        available: {for (final source in widget.sources) source.kind},
      ),
    );
    final size = chosenImportFileSize(l10n, sizeBytes);
    final lines = [
      if (name != null)
        l10n.importReviewChosenFileDetails(kind, size)
      else
        size,
      if (counts != null)
        counts.programs > 0
            ? l10n.importReviewChosenFileDancesAndPrograms(
                counts.dances,
                counts.programs,
              )
            : l10n.importReviewChosenFileDances(counts.dances),
    ];
    final theme = Theme.of(context);
    final clear = TextButton(
      key: ValueKey('$keyName-clear'),
      onPressed: onClear,
      child: Text(l10n.importReviewChosenFileClear),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name ?? title ?? kind, style: theme.textTheme.bodyLarge),
        Text(
          lines.join('\n'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    return Card(
      key: ValueKey(keyName),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        // On a narrow screen or with large text, Clear goes under the
        // details so it never squeezes the file name into broken words, as
        // [_buildImportAction] stacks its button.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked =
                constraints.maxWidth < 480 ||
                MediaQuery.textScalerOf(context).scale(14) > 21;
            final row = Row(
              crossAxisAlignment: stacked
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                const ExcludeSemantics(child: Icon(Icons.description_outlined)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: text),
                if (!stacked) clear,
              ],
            );
            if (!stacked) return row;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row,
                Align(alignment: AlignmentDirectional.centerEnd, child: clear),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildInput(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasContent =
        !_showPublishedCatalog &&
        (_isByteSource
            ? _payloadBytes != null
            : _textPayload.trim().isNotEmpty);
    // While a file pick or URL fetch is in flight, lock every input so a
    // late-completing pick/fetch can't overwrite the payload or clobber
    // `_sourceUri` under the user, and so planning can't start on stale input.
    final busy = _picking || _fetching || _codeSource != null;
    final camera = PhotoCaptureScope.of(context);
    final photoTextButton = _photoTextButton(context, busy: busy);
    final isUrlSource = _selected.urlBuilder != null;
    final titlePreflight = _isPastedTextSource
        ? preflightTitleList(_pasteController.text)
        : null;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (_sourcePickerSources.length > 1 && !_isPublishedImport) ...[
          Text(
            l10n.importReviewSourceLabel,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          AppDropdownField<ImportSource>(
            key: const ValueKey('import-source-select'),
            compact: true,
            semanticLabel: l10n.importReviewSourceLabel,
            value: _showPublishedCatalog ? _publishedCatalogSource : _selected,
            onChanged: busy
                ? null
                : (source) {
                    if (source == _publishedCatalogSource) {
                      setState(() {
                        _showPublishedCatalog = true;
                        _publishedEntry = null;
                        _publishedArchiveBytes = null;
                      });
                      return;
                    }
                    setState(() {
                      _showPublishedCatalog = false;
                      _publishedEntry = null;
                      _publishedArchiveBytes = null;
                      _selected = source;
                      // A deliberate pick disables URL auto-detection so it is
                      // never silently reverted as the user edits the URL.
                      _sourceManuallySelected = true;
                      // Selecting a new source drops any stale fetch error and
                      // URL provenance: the fetched-from URL belonged to the
                      // previous source/adapter, so carrying it onto the next
                      // plan would misattribute provenance. The payload is left
                      // for the user (they may re-fetch or paste); it plans as
                      // a paste (uri == null) until a fresh fetch sets it.
                      _fetchError = null;
                      _sourceUri = null;
                      // Binary payloads belong to a specific byte source; drop
                      // them when switching so a `.USR` can't plan through a
                      // text adapter (or vice versa).
                      _payloadBytes = null;
                      _usrArchive = null;
                      // A cap refusal belongs to the title-list source; it must
                      // not linger over a different source's input, nor a
                      // paste refusal over another source's.
                      _titleListError = null;
                      _pasteError = null;
                    });
                  },
            entries: [
              for (final source in _sourcePickerSources)
                AppDropdownEntry<ImportSource>(
                  value: source,
                  label: source == _publishedCatalogSource
                      ? l10n.publishedCollectionsTitle
                      : importSourceLabel(l10n, source.kind),
                ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (_showPublishedCatalog) ...[
          PublishedCollectionCatalog(
            key: const ValueKey('inline-published-collection-catalog'),
            service: widget.publishedCollectionService,
            statusLoader: _publishedCollectionStatus,
            onImport: _selectPublishedCollection,
          ),
          const SizedBox(height: 16),
        ],
        if (_showPublishedCatalog) ...[
          const SizedBox.shrink(),
        ] else if (_isPublishedImport) ...[
          Text(
            l10n.importReviewDancesFromSource(
              importSourceLabel(l10n, _selected.kind),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(l10n.importReviewGenericSubtitle),
        ] else if (_isByteSource) ...[
          Text(
            l10n.importReviewFromSource(
              importSourceLabel(l10n, _selected.kind),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(switch (_selected.kind) {
            ImportSourceKind.csv => l10n.importCsvSaveAsHint,
            ImportSourceKind.textDocument => l10n.importTextHint,
            ImportSourceKind.danceOrganiser => l10n.importDanceOrganiserHint,
            _ => l10n.importReviewUsrSubtitle,
          }),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const ValueKey('import-choose-usr-file'),
            onPressed: busy ? null : _chooseUsrFile,
            icon: const Icon(Icons.folder_open_outlined),
            label: Text(switch (_selected.kind) {
              ImportSourceKind.csv => l10n.importCsvPickFile,
              ImportSourceKind.textDocument => l10n.importTextPickFile,
              ImportSourceKind.danceOrganiser =>
                l10n.importDanceOrganiserPickFile,
              _ => l10n.importReviewChooseUsr,
            }),
          ),
          if (_selected.kind == ImportSourceKind.textDocument &&
              photoTextButton != null) ...[
            const SizedBox(height: AppSpacing.sm),
            photoTextButton,
          ],
          if (_payloadBytes case final bytes?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: _buildChosenFile(
                context,
                keyName: 'import-usr-chosen',
                name: _payloadBytesName,
                title: _payloadIsPhotoText ? l10n.importPhotoTextChosen : null,
                sizeBytes: bytes.length,
                onClear: busy
                    ? null
                    : () => setState(() {
                        _photoText = null;
                        _payloadBytes = null;
                        _payloadBytesName = null;
                        _usrArchive = null;
                        _csvMapping = null;
                        _csvText = null;
                        _textSource = null;
                      }),
              ),
            ),
        ] else if (_isPastedTextSource) ...[
          Text(
            l10n.importReviewDancesFromSource(
              importSourceLabel(l10n, _selected.kind),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(l10n.importReviewTitleListSubtitle),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('import-titles-field'),
            controller: _pasteController,
            minLines: 6,
            maxLines: 14,
            enabled: !busy,
            onChanged: (_) {
              // A fresh edit invalidates any prior cap refusal, and the live
              // count below has to keep up with what is actually in the box.
              _sourceUri = null;
              setState(() => _titleListError = null);
            },
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: l10n.importReviewPasteTitles,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.importReviewTitleListCount(titlePreflight!.distinctTitleCount),
            key: const ValueKey('import-titles-count'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (titlePreflight.duplicateLines > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(
                l10n.importReviewTitleListDuplicates(
                  titlePreflight.duplicateLines,
                ),
                key: const ValueKey('import-titles-duplicates'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (_titleListError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Row(
                  key: const ValueKey('import-titles-error'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 16,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _titleListError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ] else ...[
          Text(
            l10n.importReviewDancesFromSource(
              importSourceLabel(l10n, _selected.kind),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(l10n.importReviewGenericSubtitle),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('import-choose-file'),
                onPressed: busy ? null : _chooseFile,
                icon: const Icon(Icons.folder_open_outlined),
                label: Text(l10n.importReviewChooseFile),
              ),
              if (camera != null)
                _codeButton(
                  _CodeSource.camera,
                  key: const ValueKey('import-scan-dance-code'),
                  icon: Icons.qr_code_scanner,
                  label: l10n.importScanDanceCode,
                  busy: busy,
                ),
              _codeButton(
                _CodeSource.picture,
                key: const ValueKey('import-dance-code-picture'),
                icon: Icons.qr_code_2,
                label: l10n.importDanceCodePicture,
                busy: busy,
              ),
              ?photoTextButton,
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('import-url-field'),
                  controller: _urlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enabled: !busy,
                  onChanged: (value) {
                    final detected = _sourceManuallySelected
                        ? null
                        : detectSourceForUrl(value, widget.sources);
                    final clearError = _fetchError != null;
                    if (detected != null && detected != _selected) {
                      // Auto-flip the source selector to match the pasted URL's
                      // host (manual selection would have short-circuited above).
                      setState(() {
                        _selected = detected;
                        _fetchError = null;
                        _sourceUri = null;
                      });
                    } else if (clearError) {
                      setState(() => _fetchError = null);
                    }
                  },
                  onSubmitted: (_) => busy ? null : _fetchFromUrl(),
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    labelText: isUrlSource
                        ? l10n.importReviewUrlLabel
                        : l10n.importReviewUrlLabelGeneric,
                    hintText: isUrlSource
                        ? l10n.importReviewUrlHint
                        : l10n.importReviewUrlHintGeneric,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                key: const ValueKey('import-fetch-url'),
                style: tonalButtonStyle(Theme.of(context).colorScheme),
                onPressed: busy ? null : _fetchFromUrl,
                icon: _fetching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined),
                label: Text(l10n.importReviewFetch),
              ),
            ],
          ),
          if (_fetchError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              // Announced as it appears, as the paste and title-list errors
              // are: a refused fetch otherwise changes nothing a screen
              // reader would read out.
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Row(
                  key: const ValueKey('import-url-error'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 16,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _fetchError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (_textFile case final file?) ...[
            _buildChosenFile(
              context,
              keyName: 'import-chosen-file',
              name: file.name,
              sizeBytes: file.sizeBytes,
              counts: _textFileCounts,
              onClear: busy
                  ? null
                  : () => setState(() {
                      _dropTextFile();
                      _payloadFromFile = false;
                      _pasteError = null;
                    }),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const ValueKey('import-paste-field'),
            controller: _pasteController,
            minLines: 4,
            maxLines: 10,
            // A chosen file is planned instead of the box, so typing here
            // would do nothing until the file is cleared (#3131).
            enabled: !busy && _textFile == null,
            onChanged: (_) {
              // Editing the payload by hand drops any URL provenance so the
              // import is recorded as a paste (uri == null).
              _sourceUri = null;
              _payloadFromFile = false;
              setState(() => _pasteError = null);
            },
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: l10n.importReviewPasteJson,
            ),
          ),
          if (_pasteError != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Row(
                  key: const ValueKey('import-paste-error'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 16,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _pasteError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
        if (!_showPublishedCatalog) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const ValueKey('import-continue'),
            onPressed: (hasContent && !busy) ? _plan : null,
            icon: const Icon(Icons.playlist_add_check),
            label: Text(l10n.importReviewReviewButton),
          ),
        ],
      ],
    );
  }

  Widget _buildReview(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final batch = _batch;
    if (_planError != null) {
      return _buildMessage(
        context,
        icon: Icons.error_outline,
        title: l10n.importReviewCouldNotRead,
        // Never the exception text: `_planError` can be any object, including
        // a programmer error that echoes pasted content (CWE-209). The shape is
        // already logged by the catch sites.
        detail: l10n.importReviewPlanFailedBody,
      );
    }
    if (batch == null) return const SizedBox.shrink();

    final unreadable = batch.errors;
    final titleList = _titleList;
    // File-level concerns (an incomplete .USR, an archive from a newer app
    // version). Shown on every outcome below, including "nothing importable":
    // a file that lost all its dances is exactly where the user needs the why.
    final batchWarnings = batch.warnings.isEmpty
        ? null
        : _buildBatchWarnings(context, batch.warnings);
    if (batch.records.isEmpty) {
      // A pasted title list with nothing importable is not a dead end (issue
      // #823): the whole point of listing every pasted title is that "you
      // already have these six, and these two couldn't be found" is a useful
      // answer in itself. Fall through to the grouped review instead of the
      // generic "no dances" message.
      if (titleList != null && titleList.rows.isNotEmpty) {
        return _buildTitleListOnlyReview(context, titleList);
      }
      // A shared bundle can legitimately carry programs but no dances (e.g. a
      // program of only free-text/announcement slots). It passed intake (which
      // rejects only a bundle with neither dances nor programs), so the review
      // must still let the user consent to importing the programs — dead-ending
      // on "no dances" would regress the pre-#432 behavior that imported such
      // bundles. Also applies to a manually picked .ccshare (issue #852).
      // Only fall through here when there is nothing importable at all.
      final sharedBundle = _effectiveSharedBundle;
      if (unreadable.isEmpty &&
          sharedBundle != null &&
          sharedBundle.archive.programs.isNotEmpty) {
        return _buildSharedProgramsOnlyReview(
          context,
          sharedBundle.archive.programs.length,
          banner: batchWarnings,
        );
      }
      // A Dance Organiser file can hold events and no dances (#2807), or
      // dances none of which could be read: its events still come across as
      // programs, so offer them, as the reader reads either without the other.
      if (_doEventsPreview case final preview? when preview.events > 0) {
        return _buildFileProgramsOnlyReview(
          context,
          summary: _buildDanceOrganiserEvents(context, preview),
          canImport: _doImportEvents,
          banner: batchWarnings,
          unreadable: unreadable,
        );
      }
      // Likewise a `.USR` file with sets and no dances to import: its sets
      // come across as programs whatever happens to its dances.
      if (_usrArchive?.sets case final sets? when sets.isNotEmpty) {
        return _buildFileProgramsOnlyReview(
          context,
          summary: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.event_note_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLocalizations.of(
                    context,
                  ).importReviewUsrProgramsOnly(sets.length),
                  key: const ValueKey('import-count-label'),
                ),
              ),
            ],
          ),
          canImport: true,
          banner: batchWarnings,
          unreadable: unreadable,
        );
      }
      return _buildMessage(
        context,
        banner: batchWarnings,
        icon: unreadable.isEmpty ? Icons.inbox_outlined : Icons.error_outline,
        title: unreadable.isEmpty
            ? l10n.importReviewNoDancesTitle
            : l10n.importReviewCouldNotRead,
        detail: unreadable.isEmpty
            ? l10n.importReviewNoDancesBody
            : unreadable
                  .map((e) => importRecordErrorMessage(l10n, e))
                  .join('\n'),
      );
    }

    final (commitBatch, _, skipped, selectedRows) = _buildCommitBatch();
    final importable = commitBatch.records.length;
    final narrowed = _reviewSelectedRows;
    bool shows(int i) => narrowed == null || narrowed.contains(i);
    // A shared bundle (share-target or manual pick, issue #852/#869) commits
    // programs regardless of how dance rows are dispositioned, so the button
    // gate must account for programs — not just the dance count. Mirrors the
    // identical check at the top of this method that routes zero-dance archives
    // to _buildSharedProgramsOnlyReview. A `.USR` file's sets are committed
    // as programs the same way, so a re-import that leaves every known dance
    // at Skip can still bring in new or changed sets.
    final effectiveBundle = _effectiveSharedBundle;
    final programCount =
        effectiveBundle?.archive.programs.length ??
        _usrArchive?.sets.length ??
        (_doImportEvents ? _doEventsPreview?.events : null) ??
        0;
    final hasPrograms = programCount > 0;
    // How many *distinct* existing local dances a commit would overwrite (issue
    // #446): the unique target ids across rows the user has set to link to an
    // existing dance (Link and the variation block's "Same dance" share
    // `_ActionKind.link`; the pipeline rewrites the matched dance from the
    // incoming record for both). Rows set to "Re-import onto …" are counted
    // apart, for [_buildReimportWarning], since a re-import replaces only the
    // choreography (INTAKE-7). Both exclude rows already
    // committed on their own via Edit. Counting unique targets (not rows) is
    // deliberate — planning reuses one DedupeIndex, so several incoming records
    // that share a provenance key can all target the same local dance; only
    // that one dance is overwritten. Mirrors [_buildCommitBatch]'s one-row-per-
    // ambiguity-group backstop, so a row it would skip is not counted.
    // Surfaced as a warning before commit so an overwrite is always a
    // deliberate choice, never silent.
    final decidedGroups = <String>{
      for (var i = 0; i < _ambiguousGroupOfRow.length; i++)
        if (_committed.contains(i) && _ambiguousGroupOfRow[i] != null)
          _ambiguousGroupOfRow[i]!,
    };
    // A link replaces its target; a re-import replaces only the choreography,
    // plus the title and credit when its box is ticked. A target both kinds
    // name in one batch is counted once, as replaced.
    final overwriteTargets = <String>{};
    final reimportTargets = <String>{};
    final retitleTargets = <String>{};
    // Re-imports that make an English dance another form, removing its
    // Barnes reference or Starts improper mark (each row names which).
    final removingTargets = <String>{};
    var dancesWithPassages = 0;
    for (var i = 0; i < _choices.length; i++) {
      if (_committed.contains(i) || _choices[i].kind == _ActionKind.skip) {
        continue;
      }
      if (batch.records[i].draft.repeatedPassages.isNotEmpty) {
        dancesWithPassages++;
      }
      if (i < _ambiguousGroupOfRow.length &&
          _ambiguousGroupOfRow[i] != null &&
          !decidedGroups.add(_ambiguousGroupOfRow[i]!)) {
        continue;
      }
      final kind = _choices[i].kind;
      final target = _choices[i].linkTargetId;
      if (target == null) continue;
      if (kind == _ActionKind.link) {
        overwriteTargets.add(target);
      } else if (kind == _ActionKind.reimport) {
        reimportTargets.add(target);
        if (_choices[i].alsoTitleAndCredit) retitleTargets.add(target);
        if (_reimportFormChanges[i] case final change?
            when change.dropsBarnesReference ||
                change.dropsImproper ||
                change.dropsTempo ||
                change.dropsBeatsPerBar) {
          removingTargets.add(target);
        }
      }
    }
    reimportTargets.removeAll(overwriteTargets);
    retitleTargets.removeAll(overwriteTargets);
    removingTargets.removeAll(overwriteTargets);
    final overwriteCount = overwriteTargets.length;
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('import-review-list'),
            padding: const EdgeInsets.all(AppSpacing.sm),
            children: [
              if (_showSoftCapWarning) _buildSoftCapWarning(context),
              if (effectiveBundle != null)
                _buildSharedContents(context, effectiveBundle.archive),
              ?batchWarnings,
              if (unreadable.isNotEmpty) _buildBatchErrors(context, unreadable),
              // The tools that choose rows are for the whole list; while it
              // is narrowed to the selection they would change rows out of
              // view, so they wait for Show all.
              if (narrowed == null && _doFacts.any((f) => f != null))
                _buildDanceOrganiserFilters(context, batch),
              if (_doEventsPreview case final preview? when preview.events > 0)
                _buildDanceOrganiserEvents(context, preview),
              if (narrowed == null && _hasBulkTargets(batch))
                _buildBulkControls(context, batch),
              if (titleList != null) _buildTitleListSummary(context, titleList),
              if (titleList != null && titleList.stoppedAfterConnectionFailure)
                _buildTitleListConnectionBanner(context),
              ?_buildReviewSelectedControl(
                context,
                selected: selectedRows,
                total: batch.records.length,
              ),
              for (var i = 0; i < batch.records.length; i++)
                if (shows(i)) ...[
                  if (_isFirstShownRowOfAmbiguousGroup(i, shows))
                    _buildAmbiguousGroupHeading(context, i),
                  _buildRow(context, i, batch.records[i]),
                ],
              if (titleList != null && narrowed == null)
                ..._buildTitleListGroups(context, titleList),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_committed.isNotEmpty) ...[
                  _buildAlreadyImportedNote(context, _committed.length),
                  const SizedBox(height: 8),
                ],
                if (dancesWithPassages > 0) ...[
                  NoticeCard(
                    key: const ValueKey('import-passages-notice'),
                    kind: NoticeKind.info,
                    child: Text(
                      l10n.importReviewPassagesNotice(dancesWithPassages),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (overwriteCount > 0) ...[
                  _buildOverwriteWarning(context, overwriteCount),
                  const SizedBox(height: 8),
                ],
                if (reimportTargets.isNotEmpty) ...[
                  _buildReimportWarning(
                    context,
                    reimportTargets.length,
                    retitleTargets.length,
                    removingTargets.length,
                  ),
                  const SizedBox(height: 8),
                ],
                _buildImportAction(
                  context,
                  counts: _buildImportCounts(
                    context,
                    dances: importable,
                    total: batch.records.length,
                    skipped: skipped,
                    programs: programCount,
                  ),
                  onPressed: (importable == 0 && !hasPrograms) ? null : _commit,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// **Review selected** (#3131): narrows the list to the [selected] rows, the
  /// ones Import would bring in, offered while some but not all of the
  /// [total] rows are set to be imported; once narrowed, says how many it
  /// shows and offers **Show all**. Null when there is nothing to narrow.
  Widget? _buildReviewSelectedControl(
    BuildContext context, {
    required List<int> selected,
    required int total,
  }) {
    final l10n = AppLocalizations.of(context);
    final narrowed = _reviewSelectedRows;
    if (narrowed != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xxs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // Announced as it appears, so a screen reader hears that the
            // list below now holds only the selection.
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                l10n.importReviewShowingSelected(narrowed.length),
                key: const ValueKey('import-review-showing-selected'),
              ),
            ),
            TextButton(
              key: const ValueKey('import-review-show-all'),
              focusNode: _showAllFocus,
              onPressed: () => _setReviewSelected(null),
              child: Text(l10n.importReviewShowAll),
            ),
          ],
        ),
      );
    }
    // Rows already brought in with Import and edit are not to decide, so
    // narrowing that would hide only them is not offered.
    if (selected.isEmpty || selected.length >= total - _committed.length) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
          key: const ValueKey('import-review-selected'),
          focusNode: _reviewSelectedFocus,
          onPressed: () => _setReviewSelected(selected.toSet()),
          icon: const Icon(Icons.filter_list),
          label: Text(l10n.importReviewSelectedOnly(selected.length)),
        ),
      ),
    );
  }

  /// The note above Import once [count] dances came in through **Import and
  /// edit** (#3131): they are in the collection already, and leaving the
  /// review does not take them out.
  Widget _buildAlreadyImportedNote(BuildContext context, int count) => Row(
    key: const ValueKey('import-already-imported-note'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const ExcludeSemantics(child: Icon(Icons.info_outline, size: 18)),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          AppLocalizations.of(context).importReviewAlreadyImported(count),
        ),
      ),
    ],
  );

  Widget _buildImportAction(
    BuildContext context, {
    required Widget counts,
    required VoidCallback? onPressed,
  }) {
    final button = FilledButton.icon(
      key: const ValueKey('import-commit-button'),
      onPressed: onPressed,
      icon: const Icon(Icons.download_done),
      label: Text(AppLocalizations.of(context).importAction),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 480 ||
            MediaQuery.textScalerOf(context).scale(14) > 21) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              counts,
              const SizedBox(height: AppSpacing.sm),
              Align(alignment: Alignment.centerRight, child: button),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: counts),
            const SizedBox(width: AppSpacing.sm),
            button,
          ],
        );
      },
    );
  }

  Widget _buildImportCounts(
    BuildContext context, {
    required int dances,
    required int total,
    required int skipped,
    required int programs,
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.importReviewWillImport(dances, total),
          key: const ValueKey('import-count-label'),
        ),
        if (programs > 0)
          Text(
            l10n.importReviewWillImportPrograms(programs),
            key: const ValueKey('import-programs-label'),
          ),
        if (skipped > 0)
          Text(
            l10n.importReviewSkippedDances(skipped),
            key: const ValueKey('import-skipped-label'),
          ),
      ],
    );
  }

  Widget _buildSharedContents(BuildContext context, CompendiumArchive archive) {
    final l10n = AppLocalizations.of(context);
    final counts = [
      (archive.dances.length, l10n.collectionDanceCount),
      (archive.choreographers.length, l10n.sharedImportChoreographerCount),
      (archive.programs.length, l10n.programsCount),
      (archive.venues.length, l10n.settingsSyncNoticeCountVenue),
      (archive.difficultyLevels.length, l10n.settingsSyncNoticeCountDifficulty),
      (
        archive.publishedSources.length,
        l10n.settingsSyncNoticeCountPublishedSource,
      ),
      (archive.customFields.length, l10n.settingsSyncNoticeCountCustomField),
      (archive.tags.length, l10n.settingsSyncNoticeCountTag),
      (archive.deletedTags.length, l10n.sharedImportDeletedTagCount),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.sharedImportFileContents(
              compendiumArchiveEntityCount(archive),
            ),
            key: const ValueKey('import-file-total'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            [
              for (final (count, label) in counts)
                if (count > 0) label(count),
            ].join(' · '),
            key: const ValueKey('import-file-breakdown'),
          ),
        ],
      ),
    );
  }

  /// The review body for a pasted title list that produced **nothing**
  /// importable — every title was either already in the collection or could not
  /// be found (issue #823).
  ///
  /// Deliberately not the generic "no dances found" dead end: that answer
  /// ("which of these do I already have?") is worth showing on its own, and a
  /// caller who pasted twelve titles and got none needs to see which six she
  /// owns and which two the app couldn't find, because those need completely
  /// different follow-up.
  ///
  /// It carries a Back affordance for the same reason the generic dead end does:
  /// there is no Import button on this screen, so without one the only way on is
  /// to close the whole import and start again — losing the answer she just
  /// asked for. Returning here resets the same state the generic message's
  /// button does.
  Widget _buildTitleListOnlyReview(
    BuildContext context,
    TitleListResolution titleList,
  ) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      key: const ValueKey('import-review-list'),
      padding: const EdgeInsets.all(AppSpacing.sm),
      children: [
        _buildTitleListSummary(context, titleList),
        if (titleList.stoppedAfterConnectionFailure)
          _buildTitleListConnectionBanner(context),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Text(
            l10n.importReviewTitleListNothingToImport,
            key: const ValueKey('import-titles-nothing-to-import'),
          ),
        ),
        ..._buildTitleListGroups(context, titleList),
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const ValueKey('import-back-to-input'),
              onPressed: () => setState(_resetToInput),
              icon: const Icon(Icons.arrow_back),
              label: Text(l10n.commonBack),
            ),
          ),
        ),
      ],
    );
  }

  /// The banner heading the title-list review: how many titles were pasted and
  /// how they split across the three groups, so the shape of the answer is
  /// legible before scrolling.
  Widget _buildTitleListSummary(
    BuildContext context,
    TitleListResolution titleList,
  ) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final owned = titleList.countIn(TitleListGroup.alreadyInCollection);
    final notFound = titleList.countIn(TitleListGroup.notFound);
    final toImport = titleList.countIn(TitleListGroup.toImport);
    final ambiguous = titleList.countIn(TitleListGroup.ambiguous);
    final parts = <String>[
      l10n.importReviewTitleListToImport(toImport),
      if (ambiguous > 0) l10n.importReviewTitleListAmbiguous(ambiguous),
      l10n.importReviewTitleListOwned(owned),
      l10n.importReviewTitleListNotFound(notFound),
    ];
    return Container(
      key: const ValueKey('import-titles-summary'),
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: AppShapes.borderRadiusSmall,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.importReviewTitleListPasted(titleList.rows.length),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(parts.join(' · ')),
          if (titleList.duplicateLines > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text(
                l10n.importReviewTitleListDuplicates(titleList.duplicateLines),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  /// The two non-actionable groups, in the order a caller reads them: the
  /// dances she already owns, then the ones nothing could be found for. Both are
  /// omitted when empty. Each row states *why* it is here, because "already had
  /// it" and "couldn't find it" need completely different follow-up (issue
  /// #823).
  List<Widget> _buildTitleListGroups(
    BuildContext context,
    TitleListResolution titleList,
  ) {
    final l10n = AppLocalizations.of(context);
    final owned = titleList.rowsIn(TitleListGroup.alreadyInCollection).toList();
    final notFound = titleList.rowsIn(TitleListGroup.notFound).toList();
    return [
      if (owned.isNotEmpty)
        _buildTitleListGroup(
          context,
          key: 'owned',
          icon: Icons.library_add_check_outlined,
          heading: l10n.importReviewTitleListOwned(owned.length),
          rows: owned,
          detail: (row) => switch (row.localMatchCount) {
            1 =>
              row.localAuthors.isEmpty
                  ? l10n.importReviewTitleListOwnedUnknownAuthor
                  : l10n.importReviewTitleListOwnedBy(
                      // A name stored family name first keeps its comma, so
                      // the names are then set apart with semicolons.
                      joinPersonNames(
                        row.localAuthors,
                        separator: l10n.commonListSeparator,
                      ),
                    ),
            _ => l10n.importReviewTitleListOwnedMany(row.localMatchCount),
          },
        ),
      if (notFound.isNotEmpty)
        _buildTitleListGroup(
          context,
          key: 'not-found',
          icon: Icons.search_off_outlined,
          heading: l10n.importReviewTitleListNotFound(notFound.length),
          rows: notFound,
          detail: (row) => titleListNotFoundReasonMessage(l10n, row.reason!),
        ),
    ];
  }

  Widget _buildTitleListGroup(
    BuildContext context, {
    required String key,
    required IconData icon,
    required String heading,
    required List<TitleListRow> rows,
    required String Function(TitleListRow) detail,
  }) {
    final theme = Theme.of(context);
    return Card(
      key: ValueKey('import-titles-group-$key'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(heading, style: theme.textTheme.titleSmall),
                ),
              ],
            ),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Column(
                  key: ValueKey('import-titles-$key-${row.title}'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.title, style: theme.textTheme.bodyLarge),
                    Text(
                      detail(row),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Whether the shared bundle exceeds the soft entity cap (issue #432). True
  /// on the OS share-target path ([widget.sharedBundle]) and also when the
  /// current planned text ([_textPayload]) decodes to a bundle with programs
  /// ([_effectivePickedBundle], issue #852). The banner tracks that text as
  /// decoded by the last [_plan].
  bool get _showSoftCapWarning {
    final bundle = _effectiveSharedBundle;
    return bundle != null && bundle.entityCount > kSharedBundleSoftCapEntities;
  }

  /// The single batch-level notice shown when a connection failure ended the
  /// title lookups early ([TitleListResolution.stoppedAfterConnectionFailure]);
  /// the per-row reasons then read "check your connection" instead of
  /// repeating the explanation under every unsearched title.
  Widget _buildTitleListConnectionBanner(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = l10n.importTitleListConnectionBanner;
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.importReviewWarningPrefix(message),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: NoticeCard(
            key: const ValueKey('import-titles-connection-banner'),
            kind: NoticeKind.warning,
            icon: Icons.wifi_off,
            child: Text(message),
          ),
        ),
      ),
    );
  }

  /// An accessible advisory banner shown when a **shared** bundle carries more
  /// than [kSharedBundleSoftCapEntities] entities (issue #432). It is a soft
  /// warning, not a block: the Import button stays enabled and the user can
  /// still proceed. Like the overwrite warning it is a non-blocking notice, so
  /// it uses the warning (tertiary) palette, not the error one.
  Widget _buildSoftCapWarning(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = l10n.sharedImportSoftCapWarning(
      _effectiveSharedBundle!.entityCount,
    );
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.importReviewWarningPrefix(message),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: NoticeCard(
            key: const ValueKey('import-soft-cap-warning'),
            kind: NoticeKind.warning,
            icon: Icons.info_outline,
            child: Text(
              message,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }

  /// The review body for a shared bundle that carries **programs but no dances**
  /// (issue #432). Such a bundle is valid (intake only rejects one with neither),
  /// and the pre-#432 auto-commit path imported it — so the consent screen must
  /// still offer an Import (routing through the same [_commit] → archive-importer
  /// path, which commits the programs and any venues from an empty dance batch),
  /// rather than dead-ending on the generic "no dances" message. Shows the
  /// soft-cap warning if applicable and offers the same result and Undo.
  Widget _buildSharedProgramsOnlyReview(
    BuildContext context,
    int programCount, {
    Widget? banner,
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('import-review-list'),
            padding: const EdgeInsets.all(AppSpacing.sm),
            children: [
              if (_showSoftCapWarning) _buildSoftCapWarning(context),
              _buildSharedContents(context, _effectiveSharedBundle!.archive),
              ?banner,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.event_note_outlined),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(l10n.sharedImportProgramsOnly(programCount)),
                  ),
                ],
              ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: _buildImportAction(
              context,
              counts: _buildImportCounts(
                context,
                dances: 0,
                total: 0,
                skipped: 0,
                programs: programCount,
              ),
              onPressed: _commit,
            ),
          ),
        ),
      ],
    );
  }

  /// The review of a file with programs and no dances to import (a Dance
  /// Organiser file's events, a `.USR` file's sets): [summary] of what comes
  /// across, any dance rows that could not be read, Back to choose another
  /// file, and Import while [canImport]. Commits through the same [_commit]
  /// as a file with dances, with no dance rows.
  Widget _buildFileProgramsOnlyReview(
    BuildContext context, {
    required Widget summary,
    required bool canImport,
    Widget? banner,
    List<ImportError> unreadable = const [],
  }) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('import-review-list'),
            padding: const EdgeInsets.all(AppSpacing.sm),
            children: [
              ?banner,
              if (unreadable.isNotEmpty)
                _buildBatchErrors(
                  context,
                  unreadable,
                  title: l10n.importReviewDancesUnreadableProgramsRemain(
                    unreadable.length,
                  ),
                ),
              summary,
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            // Back to the input step, as a file whose dances could not be
            // read offered before it had this review: the wrong file can be
            // swapped without closing the import.
            child: OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: AppSpacing.sm,
              overflowSpacing: AppSpacing.xs,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('import-back-to-input'),
                  onPressed: () => setState(_resetToInput),
                  icon: const Icon(Icons.arrow_back),
                  label: Text(l10n.commonBack),
                ),
                FilledButton.icon(
                  key: const ValueKey('import-commit-button'),
                  onPressed: canImport ? _commit : null,
                  icon: const Icon(Icons.download_done),
                  label: Text(l10n.importAction),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The re-import counterpart of [_buildOverwriteWarning], styled and
  /// announced the same way: how many existing dances get new choreography,
  /// how many of those also take the file's title and credit, and how many
  /// become another dance form and lose their Barnes reference or Starts
  /// improper mark, each named on its row ([_reimportFormChanges]).
  Widget _buildReimportWarning(
    BuildContext context,
    int count,
    int retitled,
    int removing,
  ) {
    final l10n = AppLocalizations.of(context);
    final message = [
      l10n.importReviewReimportWarning(count),
      if (retitled > 0) l10n.importReviewReimportTitleWarning(retitled),
      if (removing > 0) l10n.importReviewReimportRemovesWarning(removing),
    ].join(' ');
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.importReviewWarningPrefix(message),
      child: ExcludeSemantics(
        child: NoticeCard(
          key: const ValueKey('import-reimport-warning'),
          kind: NoticeKind.warning,
          child: Text(
            message,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  /// An accessible pre-commit warning banner stating how many existing local
  /// dances a commit will overwrite (issue #446): those a link replaces. Meaning is carried by an icon
  /// and text (not color alone), and a merged [Semantics] `label` announces the
  /// count to screen readers as a warning.
  Widget _buildOverwriteWarning(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context);
    final message = l10n.importReviewOverwriteWarning(count);
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.importReviewWarningPrefix(message),
      child: ExcludeSemantics(
        child: NoticeCard(
          key: const ValueKey('import-overwrite-warning'),
          kind: NoticeKind.warning,
          child: Text(
            message,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  /// The file-level warnings from [ImportBatchResult.warnings], one bullet per
  /// distinct message (so two custom fields of the caller's that each sent a
  /// field to a numbered key get a bullet each, while identical messages,
  /// such as a code with no detail, show once). Styled and announced like [_buildOverwriteWarning]; the copy
  /// comes from [importIssueMessage], never the issue's English `message`.
  Widget _buildBatchWarnings(BuildContext context, List<ImportIssue> warnings) {
    final l10n = AppLocalizations.of(context);
    final messages = {
      for (final w in warnings) importIssueMessage(l10n, w),
    }.toList();
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.importReviewWarningPrefix(messages.join(' ')),
      child: ExcludeSemantics(
        child: NoticeCard(
          key: const ValueKey('import-batch-warnings'),
          kind: NoticeKind.warning,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final message in messages)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                  child: Text(
                    messages.length == 1 ? message : '• $message',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The records of a batch that could not be read. [title] replaces the
  /// heading, which otherwise says the rest can still be imported.
  Widget _buildBatchErrors(
    BuildContext context,
    List<ImportError> errors, {
    String? title,
  }) {
    final l10n = AppLocalizations.of(context);
    return NoticeCard(
      key: const ValueKey('import-batch-errors'),
      kind: NoticeKind.error,
      title: title ?? l10n.importReviewBatchErrors(errors.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final e in errors)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xxs),
              child: Text('• ${importRecordErrorMessage(l10n, e)}'),
            ),
        ],
      ),
    );
  }

  /// Whether row [i] is the first of its ambiguity group that [shows], so
  /// the group's heading goes above it, also when the list is narrowed to the
  /// selection (#3131) and the group's first row is out of view.
  bool _isFirstShownRowOfAmbiguousGroup(int i, bool Function(int) shows) {
    if (i >= _ambiguousGroupOfRow.length || _ambiguousGroupOfRow[i] == null) {
      return false;
    }
    for (var j = i - 1; j >= 0; j--) {
      if (_ambiguousGroupOfRow[j] != _ambiguousGroupOfRow[i]) return true;
      if (shows(j)) return false;
    }
    return true;
  }

  /// The heading introducing one ambiguity group's candidate rows.
  Widget _buildAmbiguousGroupHeading(BuildContext context, int i) {
    final l10n = AppLocalizations.of(context);
    final groupId = _ambiguousGroupOfRow[i]!;
    final group = _ambiguousReview!.groups.firstWhere(
      (group) => group.id == groupId,
    );
    final lineIndex = _ambiguousReview!.programLineIndexByGroup[groupId];
    return Padding(
      key: ValueKey(
        lineIndex == null
            ? 'import-ambiguous-group-$groupId'
            : 'import-program-line-$lineIndex',
      ),
      padding: const EdgeInsets.only(
        top: AppSpacing.sm,
        bottom: AppSpacing.xxs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.xxxs),
            child: Icon(Icons.help_outline, size: 18),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              lineIndex == null
                  ? l10n.importReviewAmbiguousGroup(group.label)
                  : l10n.importReviewProgramAmbiguousLine(group.label),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, int i, ImportRecordPlan plan) {
    final l10n = AppLocalizations.of(context);
    final draft = plan.draft;
    return Card(
      key: ValueKey('import-row-$i'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              spacing: AppSpacing.sm,
              overflowAlignment: OverflowBarAlignment.start,
              overflowSpacing: AppSpacing.xxs,
              children: [
                Text(
                  draft.dance.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                _qualityChip(context, draft),
              ],
            ),
            _buildMetadata(context, i, draft),
            for (final issue in draft.issues)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xxs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      issue.severity == ImportIssueSeverity.warning
                          ? Icons.warning_amber_outlined
                          : Icons.info_outline,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(importIssueMessage(l10n, issue))),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            if (_committed.contains(i))
              Row(
                key: ValueKey('import-row-$i-imported'),
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: Text(l10n.importReviewImported)),
                ],
              )
            else ...[
              _buildActions(context, i, plan.verdict),
              if (_choices[i].kind != _ActionKind.skip)
                for (final (p, passage) in draft.repeatedPassages.indexed)
                  _buildPassageQuestion(context, i, p, passage),
              // The per-row Edit commits that one dance immediately (issue
              // #266). It is suppressed for a shared bundle (issue #432) so a
              // shared file can never write before the single batch Import
              // consent, and so every imported row is covered by the batch
              // Undo. Also suppressed for a manually picked .ccshare with
              // programs (_effectiveSharedBundle, issue #852/#880) for the same
              // reason, and for a program-ambiguity candidate (issue #943):
              // [_showResult] only reports [ImportReviewScreen.onProgramCommitted]
              // from the batch commit path, so an Edit-committed candidate would
              // create a dance the program screen never learns about and can
              // never link into its slot. Title-list ambiguity candidates use
              // the same suppression to preserve one commit per group.
              if (_effectiveSharedBundle == null &&
                  (i >= _programLineOfRow.length ||
                      _programLineOfRow[i] == null) &&
                  (i >= _ambiguousGroupOfRow.length ||
                      _ambiguousGroupOfRow[i] == null)) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: ValueKey('import-row-$i-edit'),
                    onPressed: _choices[i].kind == _ActionKind.skip
                        ? null
                        : () => _editRow(i),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(l10n.importReviewImportAndEdit),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Asks whether [passage], the [index]th of row [i]'s that uses a phrase of
  /// the tune again, adds to the dance's count. It does until the user says
  /// otherwise: which of the two it is, the file can't say (ADR-014 §7).
  Widget _buildPassageQuestion(
    BuildContext context,
    int i,
    int index,
    RepeatedPassage passage,
  ) {
    final l10n = AppLocalizations.of(context);
    final draft = _batch!.records[i].draft;
    // The first line of the author's words, in this reader's terms.
    final words = stripInlineEmphasis(
      UserFiguresScope.rendererOf(context).renderFreeText(
        passage.opening.split('\n').first,
        dialectForDance(
          ActiveDialectScope.of(context).forDance(draft.dance),
          title: draft.dance.title,
          authorNames: draft.authorNames,
        ),
      ),
    );
    final cut = truncateOnRuneBoundary(words, _passageHeadingMax);
    final heading = cut.length < words.length ? '${cut.trimRight()}…' : words;
    return CheckboxListTile(
      key: ValueKey('import-row-$i-passage-$index'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: _leftOutPassages[i]?.contains(index) ?? false,
      title: Text(l10n.importReviewLeaveOutPassage(passage.steps)),
      subtitle: Text(
        l10n.importReviewLeaveOutPassageHint(heading, passage.label),
      ),
      onChanged: (value) =>
          unawaited(_setPassageLeftOut(i, index, value ?? false)),
    );
  }

  Widget _buildMetadata(
    BuildContext context,
    int index,
    StructuredDraft draft,
  ) {
    final l10n = AppLocalizations.of(context);
    final details = <String>[];
    final authors = joinPersonNames(
      draft.authorNames
          .map((author) => author.trim())
          .where((author) => author.isNotEmpty),
      separator: l10n.commonListSeparator,
    );
    if (authors.isNotEmpty) {
      details.add(l10n.importReviewMetadataAuthor(authors));
    }
    final dialect = dialectForDance(
      (ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults).forDance(
        draft.dance,
      ),
      title: draft.dance.title,
      authorNames: draft.authorNames,
    );
    details.add(
      l10n.importReviewMetadataFormation(
        formationDisplayLabel(
          l10n,
          draft.dance.shownFormation,
          FigureRenderer(shippedTaxonomies.anyForm),
          dialect,
          canonicalizeDiscouragedTerms: CanonicalDiscouragedTermsScope.of(
            context,
          ),
        ),
      ),
    );
    details.add(
      l10n.importReviewMetadataSource(
        // A row from the caller's own file records no provenance (a
        // spreadsheet, #2329; a text file, #2330; a Dance Organiser database,
        // #2806); its in-memory source label would misname it, so name the
        // source the file was chosen under instead.
        draft.raw.recordsProvenance
            ? provenanceFromLabel(l10n, draft.raw.source)
            : importSourceLabel(l10n, _selected.kind),
      ),
    );
    return Padding(
      key: ValueKey('import-row-$index-metadata'),
      padding: const EdgeInsets.only(top: AppSpacing.xxs),
      child: Text(
        details.join(' · '),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _qualityChip(BuildContext context, StructuredDraft draft) {
    final l10n = AppLocalizations.of(context);
    final quality = draft.quality;
    final label = switch (draft.dance.figuresSource) {
      UnreadableFigures() => l10n.danceFiguresUnreadable,
      DecodedFigures(:final steps)
          when steps.isEmpty && quality.totalFigures == 0 =>
        l10n.importReviewNoFigures,
      DecodedFigures() =>
        quality.isFullyCustom
            ? l10n.importReviewCustom
            : l10n.importReviewStructured(
                quality.structuredFigures,
                quality.totalFigures,
              ),
    };
    return Chip(
      key: const ValueKey('import-quality-chip'),
      padding: EdgeInsets.zero,
      labelPadding: EdgeInsets.zero,
      label: Builder(
        builder: (context) => DefaultTextStyle(
          // Measure padding with the wrapping text, not after Chip's dry layout.
          style: DefaultTextStyle.of(context).style,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            child: Text(label),
          ),
        ),
      ),
      visualDensity: VisualDensity.compact,
    );
  }

  /// Builds the "Variation?" inline-diff block for row [i]'s confident
  /// candidate whose figures genuinely differ (issue #686): a heading naming
  /// [targetTitle], the [FigureDiffView] itself, and the "also link back as
  /// a related dance" checkbox (only meaningful when the row's choice ends up
  /// being [_ActionKind.variation], but shown alongside it so the choice is
  /// visible/adjustable before committing to that option).
  Widget _buildVariationBlock(
    BuildContext context,
    int i,
    FigureDiffResult diff,
    String targetTitle,
    String targetId,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      key: ValueKey('import-row-$i-variation'),
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.importReviewVariationTitle(targetTitle),
              style: theme.textTheme.titleSmall,
            ),
            // Which of several same-titled dances this compares with
            // (#3119 F26), as its option below says it.
            if (_targetDetails(l10n, targetId) case final details?)
              Text(
                details,
                key: ValueKey('import-row-$i-variation-target'),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 2),
            Text(
              l10n.importReviewVariationBody(targetTitle),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            FigureDiffView(result: diff),
            _buildLinkBack(l10n, i, targetTitle),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkBack(AppLocalizations l10n, int i, String targetTitle) {
    final choice = _choices[i];
    return CheckboxListTile(
      key: ValueKey('import-row-$i-variation-linkback'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: choice.linkBack,
      title: Text(l10n.importReviewOptionLinkBack(targetTitle)),
      onChanged: (value) => setState(() => choice.linkBack = value ?? true),
    );
  }

  Widget _buildActions(BuildContext context, int i, DedupeVerdict verdict) {
    final l10n = AppLocalizations.of(context);
    final choice = _choices[i];
    // A record with no figures would erase the figures of any dance it
    // replaced, so no link to an existing dance is offered for it; it can
    // still be imported as a new dance (or, below, as a variation).
    final figureless = draftHasNoFigures(_batch!.records[i].draft);
    final noFiguresNote = Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Text(
        l10n.importFigurelessCannotReplace,
        key: ValueKey('import-row-$i-no-figures-note'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
    switch (verdict.kind) {
      case DedupeKind.isNew:
        final withheld = figureless
            ? const <String>{}
            : _indistinguishableTargets(verdict);
        final possible = figureless
            ? const <_Option>[]
            : _possibleTitleOptions(i, verdict, l10n, withheld: withheld);
        final group = _radioGroup(i, choice, [
          _option(i, l10n.importReviewOptionNewDance, _ActionKind.create),
          ...possible,
          _option(i, l10n.importReviewOptionSkip, _ActionKind.skip),
        ]);
        final labelStyle = Theme.of(context).textTheme.labelMedium;
        final header = <Widget>[
          if (_titleUnchecked(_batch!.records[i]))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                l10n.importReviewUncheckedTitle,
                key: ValueKey('import-row-$i-unchecked-title'),
                style: labelStyle,
              ),
            ),
          if (possible.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                l10n.importReviewPossibleTitleMatch,
                style: labelStyle,
              ),
            ),
          if (figureless && verdict.possibleMatchIds.isNotEmpty) noFiguresNote,
          if (withheld.isNotEmpty) _withheldNote(i, l10n),
        ];
        if (header.isEmpty) return group;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [...header, group],
        );
      case DedupeKind.reimport:
        final title =
            '${_titlesById[verdict.targetDanceId] ?? verdict.targetDanceId}';
        final group = _radioGroup(i, choice, [
          _option(
            i,
            l10n.importReviewOptionReimport(title),
            _ActionKind.reimport,
            targetId: verdict.targetDanceId,
          ),
          _option(i, l10n.importReviewOptionDuplicate, _ActionKind.duplicate),
          _option(i, l10n.importReviewOptionSkip, _ActionKind.skip),
        ]);
        if (choice.kind != _ActionKind.reimport) return group;
        final formNotice = danceReimportNotice(l10n, _reimportFormChanges[i]);
        // Shown only while the row is set to Re-import, the one choice it
        // changes. A CheckboxListTile reads its title, its hint (which names
        // the dance it applies to, since every re-import row has one) and its
        // state to a screen reader as one control.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            group,
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.xl),
              child: CheckboxListTile(
                key: ValueKey('import-row-$i-title-and-credit'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: choice.alsoTitleAndCredit,
                title: Text(l10n.importReviewReimportTitleAndCredit),
                subtitle: Text(
                  l10n.importReviewReimportTitleAndCreditHint(title),
                ),
                onChanged: (value) =>
                    setState(() => choice.alsoTitleAndCredit = value ?? false),
              ),
            ),
            // The dance's new form, and what that removes, on the row it
            // applies to (the maintainer's ruling, 2026-11-28).
            if (formNotice != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.xl,
                  bottom: AppSpacing.xxs,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_outlined, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        formNotice,
                        key: ValueKey('import-row-$i-form-change'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      case DedupeKind.ambiguous:
        final diffs = _confidentDiffs[i] ?? const <String, FigureDiffResult>{};
        // Targets this screen cannot tell apart are neither replaced nor
        // linked to (#3119 F26): their options would read alike.
        final withheld = _indistinguishableTargets(verdict);
        final options = <_Option>[];
        // The confident candidates (issue #685) whose figures genuinely
        // differ (issue #686), in option order. Each gets the richer
        // "Variation?" treatment instead of the plain link row: a choice
        // between importing as a distinct variation or treating it as the
        // same dance, with an inline diff against it. A confident candidate
        // whose figures are IDENTICAL falls through to the plain link row
        // below unchanged — that's #685 territory (a true duplicate).
        final differing = <String>[];
        // Whether a withheld target would otherwise have been offered: a
        // figureless row offers only variations, so a withheld plain link
        // takes nothing away from it.
        var withheldOffers = !figureless && withheld.isNotEmpty;
        for (final c in verdict.candidates) {
          final diff = c.confident ? diffs[c.danceId] : null;
          if (withheld.contains(c.danceId)) {
            if (diff != null && !diff.identical) withheldOffers = true;
            continue;
          }
          final title = _titlesById[c.danceId] ?? c.danceId;
          final details = _targetDetails(l10n, c.danceId);
          final differs = diff != null && !diff.identical;
          // Leaving figures out of the count can make the two alike. A
          // variation already chosen stays on offer then, since it is what
          // Import would do.
          final chosen =
              choice.kind == _ActionKind.variation &&
              choice.linkTargetId == c.danceId;
          if (differs || chosen) {
            if (differs) differing.add(c.danceId);
            options.add(
              _option(
                i,
                l10n.importReviewOptionVariation(title),
                _ActionKind.variation,
                targetId: c.danceId,
                subtitle: details,
              ),
            );
            if (!figureless) {
              options.add(
                _option(
                  i,
                  l10n.importReviewOptionSameDance(title),
                  _ActionKind.link,
                  targetId: c.danceId,
                  subtitle: details,
                ),
              );
            }
            continue;
          }
          if (figureless) continue;
          options.add(
            _option(
              i,
              l10n.importReviewOptionLink(title, (c.score * 100).round()),
              _ActionKind.link,
              targetId: c.danceId,
              subtitle: details,
            ),
          );
        }
        if (!figureless) {
          options.addAll(
            _possibleTitleOptions(i, verdict, l10n, withheld: withheld),
          );
        }
        // The comparison shown is the chosen target's (#3119 F26), so what
        // the caller confirms is what they compared. With one differing
        // candidate it shows at once, as before, until another target is
        // chosen; with several, only once one is chosen, and a hint says so
        // until then.
        final selected =
            (choice.kind == _ActionKind.link ||
                choice.kind == _ActionKind.variation)
            ? choice.linkTargetId
            : null;
        // A chosen target with nothing to compare (an identical edition, a
        // possible title match) shows no comparison: another target's would
        // read as this one's.
        final compareWith = differing.contains(selected)
            ? selected
            : selected == null && differing.length == 1
            ? differing.single
            : null;
        final Widget? variationBlock = compareWith == null
            ? (differing.length > 1 && selected == null
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                      child: Text(
                        l10n.importReviewCompareChoose,
                        key: ValueKey('import-row-$i-compare-choose'),
                      ),
                    )
                  : choice.kind == _ActionKind.variation && selected != null
                  ? _buildLinkBack(l10n, i, _titlesById[selected] ?? selected)
                  : null)
            : _buildVariationBlock(
                context,
                i,
                diffs[compareWith]!,
                _titlesById[compareWith] ?? compareWith,
                compareWith,
              );
        options.add(
          _option(i, l10n.importReviewOptionDuplicate, _ActionKind.duplicate),
        );
        options.add(_option(i, l10n.importReviewOptionSkip, _ActionKind.skip));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Text(
                l10n.importReviewPossibleMatch,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            if (figureless) noFiguresNote,
            if (withheldOffers) _withheldNote(i, l10n),
            ?variationBlock,
            _radioGroup(i, choice, options),
          ],
        );
    }
  }

  /// Says why a row offers none of the dances in the collection that look
  /// exactly alike ([_indistinguishableTargets], #3119 F26).
  Widget _withheldNote(int i, AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
    child: Text(
      l10n.importReviewCandidatesIndistinguishable,
      key: ValueKey('import-row-$i-targets-withheld'),
    ),
  );

  /// A stable identity string for the current selection, distinguishing link
  /// and variation rows by their target id (a row may offer several link
  /// candidates, or a link and a variation option for the same candidate).
  String _selectionValue(_RowChoice choice) => switch (choice.kind) {
    _ActionKind.link => 'link:${choice.linkTargetId}',
    _ActionKind.variation => 'variation:${choice.linkTargetId}',
    _ => choice.kind.name,
  };

  Widget _radioGroup(int i, _RowChoice choice, List<_Option> options) {
    return RadioGroup<String>(
      groupValue: _selectionValue(choice),
      onChanged: (value) {
        if (value == null) return;
        final option = options.firstWhere((o) => o.value == value);
        setState(() {
          choice.kind = option.kind;
          choice.linkTargetId = option.targetId;
        });
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final o in options)
            RadioListTile<String>(
              key: ValueKey('import-row-$i-${o.keySuffix}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: o.value,
              title: Text(o.label),
              subtitle: o.subtitle == null ? null : Text(o.subtitle!),
            ),
        ],
      ),
    );
  }

  /// One "same dance under another title" option per
  /// [DedupeVerdict.possibleMatchIds] entry that is not already offered as a
  /// fuzzy candidate (#1907). They are only offered: [_defaultChoice] never
  /// picks one, and the bulk controls never touch a row that has only these.
  /// A pick commits as an ordinary link, through [_planForRow].
  List<_Option> _possibleTitleOptions(
    int i,
    DedupeVerdict verdict,
    AppLocalizations l10n, {
    Set<String> withheld = const {},
  }) {
    final listed = {for (final c in verdict.candidates) c.danceId};
    return [
      for (final id in verdict.possibleMatchIds)
        if (!listed.contains(id) && !withheld.contains(id))
          _option(
            i,
            l10n.importReviewOptionPossibleTitle(_titlesById[id] ?? id),
            _ActionKind.link,
            targetId: id,
            subtitle: _targetDetails(l10n, id),
          ),
    ];
  }

  /// What tells target [danceId] apart from another its row offers under the
  /// same title (#3119 F26), per [importTargetDetails]. Null for a target
  /// whose title no other target in its row shares.
  String? _targetDetails(AppLocalizations l10n, String danceId) =>
      importTargetDetails(l10n, _targetFacts[danceId]);

  /// The targets [verdict] offers that cannot be told apart (#3119 F26), per
  /// [indistinguishableImportTargets]. Their replace, link and variation
  /// options are withheld, since a choice between options that read alike
  /// would be a guess about which dance is overwritten.
  Set<String> _indistinguishableTargets(DedupeVerdict verdict) =>
      indistinguishableImportTargets(
        _offeredTargetIds(verdict),
        titleOf: (id) => _titlesById[id] ?? id,
        factsOf: (id) => _targetFacts[id],
      );

  _Option _option(
    int i,
    String label,
    _ActionKind kind, {
    String? targetId,
    String? subtitle,
  }) {
    final value = switch (kind) {
      _ActionKind.link => 'link:$targetId',
      _ActionKind.variation => 'variation:$targetId',
      _ => kind.name,
    };
    final keySuffix = switch (kind) {
      _ActionKind.link => 'link-$targetId',
      _ActionKind.variation => 'variation-$targetId',
      _ => kind.name,
    };
    return _Option(
      value: value,
      keySuffix: keySuffix,
      label: label,
      kind: kind,
      targetId: targetId,
      subtitle: subtitle,
    );
  }

  /// The back-to-input label, chosen by how the payload arrived rather than by
  /// source kind (CS-05): a paste or a URL fetch has no file to swap, so it
  /// reads "Try again"; a picked or shared file reads "Try another file". The
  /// Compendium JSON source takes all three, so its kind alone cannot decide.
  String _tryAgainLabel(AppLocalizations l10n) {
    // Text from a photo is corrected again, not swapped for a file.
    if (_payloadIsPhotoText) return l10n.commonTryAgain;
    // A `.USR` is only ever a picked file; a published collection keeps the
    // label it had before CS-05.
    if (_isByteSource || _isPublishedImport) {
      return l10n.importReviewTryAnother;
    }
    // The title list is typed or pasted, never picked.
    if (_isPastedTextSource) return l10n.commonTryAgain;
    return _payloadFromFile ? l10n.importReviewTryAnother : l10n.commonTryAgain;
  }

  Widget _buildMessage(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String detail,
    Widget? banner,
  }) {
    final l10n = AppLocalizations.of(context);
    return Center(
      key: const ValueKey('import-message'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?banner,
            if (banner != null) const SizedBox(height: 16),
            Icon(icon, size: 48),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(detail, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(
              key: const ValueKey('import-back-to-input'),
              onPressed: _isStandalonePublishedSeed
                  ? (widget.onClose ?? () => Navigator.of(context).pop())
                  : () => setState(_resetToInput),
              child: Text(
                _isStandalonePublishedSeed
                    ? l10n.commonBack
                    : _tryAgainLabel(l10n),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One selectable action in a row's [RadioGroup]. [value] is the group's stable
/// identity string (link options carry their target id so multiple link
/// candidates stay distinct); [kind]/[targetId] are applied to the row's choice
/// when selected.
class _Option {
  const _Option({
    required this.value,
    required this.keySuffix,
    required this.label,
    required this.kind,
    this.targetId,
    this.subtitle,
  });

  final String value;
  final String keySuffix;
  final String label;
  final _ActionKind kind;
  final String? targetId;

  /// What tells this option's target apart from another of the same title
  /// (#3119 F26), or null.
  final String? subtitle;
}

/// What a Dance Organiser file's events will become (#2807), for the review.
class _DanceOrganiserEventsPreview {
  const _DanceOrganiserEventsPreview({
    required this.events,
    required this.performed,
    required this.venueRecords,
    this.newVenues = const [],
    this.matchedVenues = const [],
  });

  final int events;
  final int performed;
  final bool venueRecords;
  final List<String> newVenues;
  final List<String> matchedVenues;
}

/// What a program-carrying import did with its programs, for the result
/// summary: every program it wrote, how many of those it updated in place,
/// and the notes it raised building them.
typedef _ProgramOutcome = ({
  List<Program> programs,
  int updated,
  List<ImportIssue> issues,
});

/// How [seedShorthandMappings] fared: each mapping it added, as stored, and
/// how many it left out because the list was full.
typedef ShorthandSeedOutcome = ({
  List<ShorthandMapping> added,
  int skippedAtCap,
});

/// `upsert`s each of [chosen] into [controller], skipping rather than
/// aborting on a refusal so one late collision cannot drop the rest. A seed
/// refused because the list is at [maxShorthandMappings] is counted in
/// `skippedAtCap`; any other refusal (a token taken while the preview was
/// open, say) is skipped silently. What it adds is returned in `added`, for
/// [undoShorthandSeed].
@visibleForTesting
Future<ShorthandSeedOutcome> seedShorthandMappings(
  ShorthandMappingsController controller,
  List<ShorthandMapping> chosen,
) async {
  final added = <ShorthandMapping>[];
  var skippedAtCap = 0;
  for (final mapping in chosen) {
    // Defensive: another shorthand with this token could have appeared while
    // the step was open. upsert throws on a duplicate; skip rather than abort
    // the batch so one late collision can't drop the rest.
    if (controller.hasToken(mapping.token)) continue;
    if (controller.mappings.length >= maxShorthandMappings) {
      skippedAtCap++;
      continue;
    }
    try {
      await controller.upsert(mapping);
      // As the controller stored it (token trimmed): a new mapping is
      // appended.
      added.add(controller.mappings.last);
    } catch (e, stackTrace) {
      // diagnostics: silent — bounds/duplicate backstop; never surface a raw
      // error to the user (this is an optional background step, and the
      // token/mapping content is unvalidated pasted import content, so it
      // isn't logged either — see `_plan`'s `logCaughtErrorTypeOnly` note
      // above for why raw pasted content isn't recorded). Debug-only print
      // remains for local diagnosis.
      if (kDebugMode) {
        debugPrint('Shorthand seed upsert failed: $e\n$stackTrace');
      }
    }
  }
  return (added: added, skippedAtCap: skippedAtCap);
}

/// Removes the shorthands a [seedShorthandMappings] call [added], for the
/// Undo after seeding. One the user has changed since (its token or its
/// figures) is theirs now and is left alone, as is one already removed.
@visibleForTesting
Future<void> undoShorthandSeed(
  ShorthandMappingsController controller,
  List<ShorthandMapping> added,
) async {
  for (final mapping in added) {
    final index = controller.mappings.indexOf(mapping);
    if (index >= 0) await controller.removeAt(index);
  }
}

/// Where **Import** reads a dance code from (#2336).
enum _CodeSource { camera, picture }
