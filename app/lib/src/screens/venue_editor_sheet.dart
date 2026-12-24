import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../diagnostics/error_log.dart';
import '../sync/sync_scope.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../widgets/confirm_discard_changes.dart';
import '../widgets/notice_card.dart';
import '../widgets/synced_text_limit.dart';

/// A modal bottom sheet for creating or editing a reusable [Venue].
///
/// A venue is a **shared** record: the same row is referenced by every program
/// held there (via `Program.venueId`), so a change here is visible on all of
/// them. The caller does the writing: it passes [show] a `save` callback,
/// which the sheet awaits before it closes, resolving to the built [Venue]
/// (or `null` when cancelled/dismissed). If the save throws, the sheet stays
/// open with every field as the user left it and says the save failed, so a
/// failed write is never silent and never reads as saved.
///
/// Closing the sheet with unsaved changes (Back, or a tap above it) asks first
/// ([DiscardChangesGuard]). The sheet cannot be swiped down: a swipe pops the
/// route directly, past that guard, so [show] turns dragging off and shows no
/// drag handle.
///
/// The [Venue] model trims and normalizes empty/whitespace optional fields to
/// `null`, so the controllers' raw text is passed straight through; only [name]
/// is validated to be non-empty.
class VenueEditorSheet extends StatefulWidget {
  const VenueEditorSheet({super.key, this.initial, this.seedName, this.save});

  /// The venue to edit; fields prefill from it. When `null` the sheet is in
  /// create mode and mints a fresh id on save.
  final Venue? initial;

  /// In create mode ([initial] `null`), prefills the name field with this text
  /// (e.g. what the user typed in the picker before choosing "Add new venue…").
  /// Ignored when editing an existing venue.
  final String? seedName;

  /// Writes the built venue. The sheet closes only once this completes; if it
  /// throws, the sheet stays open and shows the error. When null the sheet
  /// writes nothing and simply returns the venue.
  final Future<void> Function(Venue venue)? save;

  /// Opens the sheet for [initial] (or a new venue when `initial` is null),
  /// resolving to the built [Venue] once [save] has written it, or `null` if
  /// the user cancels. Pass [seedName] to prefill the name of a new venue.
  static Future<Venue?> show(
    BuildContext context, {
    Venue? initial,
    String? seedName,
    Future<void> Function(Venue venue)? save,
  }) {
    return showModalBottomSheet<Venue>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // A swipe or the drag handle would close the sheet without asking about
      // unsaved changes; see the class comment.
      enableDrag: false,
      builder: (_) =>
          VenueEditorSheet(initial: initial, seedName: seedName, save: save),
      sheetAnimationStyle: AppMotion.styleFor(context),
    );
  }

  @override
  State<VenueEditorSheet> createState() => _VenueEditorSheetState();
}

class _VenueEditorSheetState extends State<VenueEditorSheet> {
  final _formKey = GlobalKey<FormState>();

  /// A save is in flight: Save is disabled until it settles.
  bool _saving = false;

  /// The last save threw; the fields still hold what the user typed.
  bool _saveFailed = false;

  late final TextEditingController _name;
  late final TextEditingController _website;
  late final TextEditingController _sponsor;
  late final TextEditingController _address1;
  late final TextEditingController _address2;
  late final TextEditingController _city;
  late final TextEditingController _stateProv;
  late final TextEditingController _country;
  late final TextEditingController _postalCode;
  late final TextEditingController _plus4;
  late final TextEditingController _eventName;
  late final TextEditingController _time;
  late final TextEditingController _genericSchedule;
  late final TextEditingController _price;
  late final TextEditingController _contact1Name;
  late final TextEditingController _contact1Phone;
  late final TextEditingController _contact1Email;
  late final TextEditingController _contact2Name;
  late final TextEditingController _contact2Phone;
  late final TextEditingController _contact2Email;
  late final TextEditingController _notes;

  late final List<TextEditingController> _all;

  /// Each field's text as the sheet opened, in [_all]'s order, for [_dirty].
  late final List<String> _initialTexts;

  /// Notifies on any edit to any field, so the back guard is rebuilt.
  late final Listenable _anyField;

  @override
  void initState() {
    super.initState();
    final v = widget.initial;
    _name = TextEditingController(text: v?.name ?? widget.seedName ?? '');
    _website = TextEditingController(text: v?.website ?? '');
    _sponsor = TextEditingController(text: v?.sponsor ?? '');
    _address1 = TextEditingController(text: v?.address1 ?? '');
    _address2 = TextEditingController(text: v?.address2 ?? '');
    _city = TextEditingController(text: v?.city ?? '');
    _stateProv = TextEditingController(text: v?.stateProv ?? '');
    _country = TextEditingController(text: v?.country ?? '');
    _postalCode = TextEditingController(text: v?.postalCode ?? '');
    _plus4 = TextEditingController(text: v?.plus4 ?? '');
    _eventName = TextEditingController(text: v?.eventName ?? '');
    _time = TextEditingController(text: v?.time ?? '');
    _genericSchedule = TextEditingController(text: v?.genericSchedule ?? '');
    _price = TextEditingController(text: v?.price ?? '');
    _contact1Name = TextEditingController(text: v?.contact1Name ?? '');
    _contact1Phone = TextEditingController(text: v?.contact1Phone ?? '');
    _contact1Email = TextEditingController(text: v?.contact1Email ?? '');
    _contact2Name = TextEditingController(text: v?.contact2Name ?? '');
    _contact2Phone = TextEditingController(text: v?.contact2Phone ?? '');
    _contact2Email = TextEditingController(text: v?.contact2Email ?? '');
    _notes = TextEditingController(text: v?.notes ?? '');
    _all = [
      _name,
      _website,
      _sponsor,
      _address1,
      _address2,
      _city,
      _stateProv,
      _country,
      _postalCode,
      _plus4,
      _eventName,
      _time,
      _genericSchedule,
      _price,
      _contact1Name,
      _contact1Phone,
      _contact1Email,
      _contact2Name,
      _contact2Phone,
      _contact2Email,
      _notes,
    ];
    _initialTexts = [for (final c in _all) c.text];
    _anyField = Listenable.merge(_all);
    // The partial-venue hint (spec §6.13) is derived, not stored: it reacts
    // live to these fields rather than to the venue as it was when the sheet
    // opened, so filling one in makes the hint go away without a re-open.
    for (final controller in _deviceLocalControllers) {
      controller.addListener(_updateHintVisibility);
    }
  }

  /// The address block and both contact blocks (spec §6.13): device-local
  /// fields that never travel through Device Sync.
  List<TextEditingController> get _deviceLocalControllers => [
    _address1,
    _address2,
    _city,
    _stateProv,
    _country,
    _postalCode,
    _plus4,
    _contact1Name,
    _contact1Phone,
    _contact1Email,
    _contact2Name,
    _contact2Phone,
    _contact2Email,
  ];

  void _updateHintVisibility() => setState(() {});

  @override
  void dispose() {
    for (final controller in _deviceLocalControllers) {
      controller.removeListener(_updateHintVisibility);
    }
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  /// Whether closing now would lose an edit to any field.
  bool get _dirty {
    for (var i = 0; i < _all.length; i++) {
      if (_all[i].text != _initialTexts[i]) return true;
    }
    return false;
  }

  Future<void> _save() async {
    // One write at a time: a second tap before Save disables itself would
    // otherwise mint a second id and save the venue twice.
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    // Build a fresh record from the controllers so clearing an optional field
    // actually clears it. The Venue constructor normalizes empty/whitespace to
    // null, so raw text is safe to pass through; id carries over (or is minted
    // for a new venue).
    final venue = Venue(
      id: widget.initial?.id ?? uuidV4(),
      name: _name.text.trim(),
      website: _website.text,
      sponsor: _sponsor.text,
      address1: _address1.text,
      address2: _address2.text,
      city: _city.text,
      stateProv: _stateProv.text,
      country: _country.text,
      postalCode: _postalCode.text,
      plus4: _plus4.text,
      eventName: _eventName.text,
      time: _time.text,
      genericSchedule: _genericSchedule.text,
      price: _price.text,
      contact1Name: _contact1Name.text,
      contact1Phone: _contact1Phone.text,
      contact1Email: _contact1Email.text,
      contact2Name: _contact2Name.text,
      contact2Phone: _contact2Phone.text,
      contact2Email: _contact2Email.text,
      notes: _notes.text,
    );
    final save = widget.save;
    if (save != null) {
      setState(() {
        _saving = true;
        _saveFailed = false;
      });
      try {
        await save(venue);
      } catch (e, stackTrace) {
        // Any failure to write (a locked or full database, a constraint): stay
        // open with the user's edits, and say so.
        logCaughtError(e, stackTrace, source: 'venue_editor_sheet._save');
        if (!mounted) return;
        setState(() {
          _saving = false;
          _saveFailed = true;
        });
        return;
      }
      if (!mounted) return;
    }
    Navigator.of(context).pop(venue);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final isNew = widget.initial == null;
    // Pad for the on-screen keyboard so the focused field stays visible.
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return ListenableBuilder(
      listenable: _anyField,
      builder: (context, child) =>
          // While a save is in flight the sheet cannot close: closing then
          // would hide the save's failure, or ignore the cancel if it
          // succeeds.
          DiscardChangesGuard(dirty: _dirty, busy: _saving, child: child!),
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isNew ? l10n.venueNew : l10n.venueEditTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.venueEditorSharedNote,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (_showPartialVenueHint(context)) ...[
                          const SizedBox(height: 12),
                          _partialVenueHint(theme, l10n),
                        ],
                        const SizedBox(height: 16),
                        _field(
                          keyName: 'venue-name-field',
                          controller: _name,
                          label: l10n.venueEditorNameLabel,
                          autofocus: isNew,
                          validator: (value) =>
                              (value == null || value.trim().isEmpty)
                              ? l10n.venueEditorNameRequired
                              : null,
                        ),
                        _field(
                          keyName: 'venue-website-field',
                          controller: _website,
                          limit: kLinkLimit,
                          label: l10n.venueEditorWebsiteLabel,
                          keyboardType: TextInputType.url,
                        ),
                        _field(
                          keyName: 'venue-sponsor-field',
                          controller: _sponsor,
                          label: l10n.venueEditorSponsorLabel,
                        ),
                        _sectionLabel(theme, l10n.venueEditorAddressSection),
                        _field(
                          keyName: 'venue-address1-field',
                          controller: _address1,
                          label: l10n.venueEditorAddress1Label,
                        ),
                        _field(
                          keyName: 'venue-address2-field',
                          controller: _address2,
                          label: l10n.venueEditorAddress2Label,
                        ),
                        _field(
                          keyName: 'venue-city-field',
                          controller: _city,
                          label: l10n.venueEditorCityLabel,
                        ),
                        _field(
                          keyName: 'venue-state-field',
                          controller: _stateProv,
                          label: l10n.venueEditorStateLabel,
                        ),
                        _field(
                          keyName: 'venue-country-field',
                          controller: _country,
                          label: l10n.venueEditorCountryLabel,
                        ),
                        _field(
                          keyName: 'venue-postal-field',
                          controller: _postalCode,
                          label: l10n.venueEditorPostalLabel,
                        ),
                        _field(
                          keyName: 'venue-plus4-field',
                          controller: _plus4,
                          label: l10n.venueEditorPlus4Label,
                        ),
                        _sectionLabel(theme, l10n.venueEditorScheduleSection),
                        _field(
                          keyName: 'venue-event-name-field',
                          controller: _eventName,
                          label: l10n.venueEditorEventNameLabel,
                        ),
                        _field(
                          keyName: 'venue-time-field',
                          controller: _time,
                          label: l10n.venueEditorTimeLabel,
                        ),
                        _field(
                          keyName: 'venue-schedule-field',
                          controller: _genericSchedule,
                          limit: kLongTextLimit,
                          label: l10n.venueEditorScheduleLabel,
                        ),
                        _field(
                          keyName: 'venue-price-field',
                          controller: _price,
                          label: l10n.venueEditorPriceLabel,
                        ),
                        _sectionLabel(theme, l10n.venueEditorContactsSection),
                        _field(
                          keyName: 'venue-contact1-name-field',
                          controller: _contact1Name,
                          label: l10n.venueEditorContact1NameLabel,
                        ),
                        _field(
                          keyName: 'venue-contact1-phone-field',
                          controller: _contact1Phone,
                          label: l10n.venueEditorContact1PhoneLabel,
                          keyboardType: TextInputType.phone,
                        ),
                        _field(
                          keyName: 'venue-contact1-email-field',
                          controller: _contact1Email,
                          label: l10n.venueEditorContact1EmailLabel,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        _field(
                          keyName: 'venue-contact2-name-field',
                          controller: _contact2Name,
                          label: l10n.venueEditorContact2NameLabel,
                        ),
                        _field(
                          keyName: 'venue-contact2-phone-field',
                          controller: _contact2Phone,
                          label: l10n.venueEditorContact2PhoneLabel,
                          keyboardType: TextInputType.phone,
                        ),
                        _field(
                          keyName: 'venue-contact2-email-field',
                          controller: _contact2Email,
                          label: l10n.venueEditorContact2EmailLabel,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        _sectionLabel(theme, l10n.venueEditorNotesSection),
                        _field(
                          keyName: 'venue-notes-field',
                          controller: _notes,
                          limit: kLongTextLimit,
                          label: l10n.venueEditorNotesSection,
                          minLines: 2,
                          maxLines: 5,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_saveFailed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.sm,
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: NoticeCard(
                      key: const ValueKey('venue-editor-save-error'),
                      kind: NoticeKind.error,
                      child: Text(l10n.venueEditorSaveError),
                    ),
                  ),
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('venue-editor-cancel'),
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(l10n.commonCancel),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('venue-editor-save'),
                      onPressed: _saving ? null : _save,
                      child: Text(l10n.commonSave),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(ThemeData theme, String text) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xxs),
    child: Text(
      text,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.primary,
      ),
    ),
  );

  /// Whether the §6.13 partial-venue hint applies: derived live from Device
  /// Sync being on and every address/contact field currently being empty —
  /// never stored, so it needs no column, marker or provenance (spec §6.13
  /// requirement 2). Filling in any one of those fields makes it go away
  /// without reopening the sheet, and it applies the same way whether this
  /// venue is new or already existed: nothing here can tell "just arrived via
  /// sync with blank fields" apart from "never filled in locally", and the
  /// spec deliberately does not ask it to.
  bool _showPartialVenueHint(BuildContext context) {
    if (SyncScope.maybeOf(context)?.enabled != true) return false;
    return _deviceLocalControllers.every(
      (controller) => controller.text.trim().isEmpty,
    );
  }

  /// Persistent, not a snackbar (spec §6.13 requirement 1): stays on screen
  /// for as long as the condition holds. Names the address and contact
  /// *fields* that stay on this device — it must not say "contact details
  /// stay on this device", because Notes is shareable and free text, so a
  /// user's own contact info typed there does travel (requirement 3).
  Widget _partialVenueHint(ThemeData theme, AppLocalizations l10n) =>
      NoticeCard(
        key: const ValueKey('venue-partial-sync-hint'),
        kind: NoticeKind.info,
        child: Text(
          l10n.venueEditorPartialSyncHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
      );

  Widget _field({
    required String keyName,
    required TextEditingController controller,
    required String label,
    bool autofocus = false,
    int? minLines,
    int? maxLines = 1,
    List<TextInputFormatter> limit = kShortTextLimit,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextFormField(
        key: ValueKey(keyName),
        controller: controller,
        inputFormatters: limit,
        autofocus: autofocus,
        minLines: minLines,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textInputAction: maxLines == 1
            ? TextInputAction.next
            : TextInputAction.newline,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          alignLabelWithHint: (minLines ?? 1) > 1,
        ),
      ),
    );
  }
}
