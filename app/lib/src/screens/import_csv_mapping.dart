import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/csv_import_mapping.dart';
import '../search/facet_labels.dart' show danceFormLabel;
import '../data/import_error_labels.dart';
import '../theme/app_spacing.dart';
import '../widgets/app_dropdown_field.dart';
import 'custom_fields_screen.dart' show customFieldTypeLabel;
import '../diagnostics/error_log.dart';

/// Above this many dance rows the step warns that review may take a while, as
/// a large shared bundle does (`kSharedBundleSoftCapEntities`).
const int kCsvLargeBatchRows = 500;

/// The map-columns step of a spreadsheet import (#2329): between choosing the
/// file and the plan.
///
/// It shows the detected separator (changeable), whether the first row is a
/// header (detected, changeable), and one dropdown per column with a few of
/// its values, so the caller can see what each column holds. A column whose
/// header names a field, in the UI language or in English
/// ([autoMapCsvColumns]), starts mapped to it; every mapping can be changed,
/// and Ignore leaves a column out. Continue needs exactly one Title column,
/// and a type for dances that give none it reads, when some row does.
///
/// The plain-text import (#2330) reuses it with [textDocument]: it knows only
/// the text and the caller's custom fields, and hands back a
/// [CsvImportMapping].
/// The dropdown label for [mapping].
String csvTargetLabel(
  AppLocalizations l10n,
  CsvColumnMapping mapping,
  Map<String, CustomFieldDef> fields,
) => switch (mapping.target) {
  CsvColumnTarget.ignore => l10n.importCsvTargetIgnore,
  CsvColumnTarget.callingNotes when mapping.labelled =>
    l10n.importTextTargetLabelledNotes,
  CsvColumnTarget.figurePhrase => l10n.importCsvTargetPhrase(mapping.phrase!),
  CsvColumnTarget.customField => l10n.importCsvTargetExistingField(
    fields[mapping.customFieldId]?.label ?? mapping.customFieldId!,
  ),
  CsvColumnTarget.newCustomField => l10n.importCsvTargetNewField(
    customFieldTypeLabel(l10n, mapping.newFieldType!),
  ),
  final t => csvTargetHeaderNames(l10n)[t]!.first,
};

class CsvMappingStep extends StatefulWidget {
  const CsvMappingStep({
    super.key,
    required this.text,
    required this.fields,
    this.levels = const [],
    this.textDocument = false,
    this.danceLevels = const [],
    this.danceLevel = 0,
    this.onDanceLevel,
    required this.onContinue,
    required this.onBack,
  });

  /// The decoded file ([decodeCsvBytes]).
  final String text;

  /// The caller's custom fields, offered as targets.
  final List<CustomFieldDef> fields;

  /// The caller's configured difficulty levels, for reading a Level column.
  final List<DifficultyLevel> levels;

  /// Whether [text] was read from a text or Markdown file (#2330,
  /// [textDocumentToCsv]): its separator and header row are fixed, so those
  /// controls are hidden; its columns are the file's labels, and a label no
  /// field takes starts in the calling notes with the label
  /// ([textDocumentDefaultColumns]).
  final bool textDocument;

  /// For [textDocument], where its dances may start: heading levels (1 for
  /// `#`) and 0 for titles after blank lines. With more than one, the step
  /// offers them, starting at [danceLevel], and [onDanceLevel] reads the file
  /// again into a new [text]; it answers false when the file was not read
  /// again (a cap was passed), and the choice goes back to [danceLevel].
  final List<int> danceLevels;
  final int danceLevel;
  final bool Function(int level)? onDanceLevel;

  final void Function(CsvImportMapping mapping) onContinue;

  /// Back to choosing a file or a source.
  final VoidCallback onBack;

  @override
  State<CsvMappingStep> createState() => _CsvMappingStepState();
}

class _CsvMappingStepState extends State<CsvMappingStep> {
  late String _separator;
  List<List<String>> _rows = const [];
  CsvReadException? _error;
  bool _hasHeader = true;
  List<CsvColumnMapping> _columns = const [];

  /// The type of a dance that gives none the import reads, asked for while
  /// no column is mapped to Type or some row's Type is empty or unread
  /// (#2602); null until the caller chooses.
  DanceForm? _defaultForm;
  bool _started = false;

  /// Bumped to rebuild the dance-start field from [CsvMappingStep.danceLevel]
  /// after a refused choice, which the field already shows.
  int _danceStartGeneration = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _separator = widget.textDocument ? ',' : detectCsvSeparator(widget.text);
    _read(detectHeader: !widget.textDocument);
  }

  @override
  void didUpdateWidget(CsvMappingStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The text file was read again from another starting point: a label
    // the new reading still has keeps the caller's choice; other columns,
    // and the fixed title, notes and figures columns
    // ([textDocumentToCsv]), are mapped afresh. A label may share a fixed
    // column's name (`Title:`), so only label columns are matched by name.
    if (widget.text != oldWidget.text) {
      final chosen = <String, CsvColumnMapping>{
        for (final i in _labelColumns()) _rows.first[i].trim(): _columns[i],
      };
      _read(detectHeader: !widget.textDocument);
      final labels = _labelColumns().toSet();
      _columns = [
        for (final (i, column) in _columns.indexed)
          labels.contains(i) ? chosen[_rows.first[i].trim()] ?? column : column,
      ];
    }
  }

  /// The indexes of a text file's label columns: those between its title
  /// column and its notes and figures columns.
  Iterable<int> _labelColumns() {
    if (!widget.textDocument || !_hasHeader || _rows.isEmpty) return const [];
    final count = _rows.first.length < _columns.length
        ? _rows.first.length
        : _columns.length;
    return [for (var i = 1; i < count - 2; i++) i];
  }

  List<AppLocalizations> get _languages => [
    AppLocalizations.of(context),
    lookupAppLocalizations(const Locale('en')),
  ];

  int get _columnCount =>
      _rows.fold(0, (n, row) => row.length > n ? row.length : n);

  void _read({required bool detectHeader}) {
    try {
      _rows = readCsv(widget.text, separator: _separator);
      _error = null;
    } on CsvReadException catch (e, stackTrace) {
      // Shown on this step as its own message; the type is logged, never the
      // file's content (it is the caller's data).
      logCaughtErrorTypeOnly(e, stackTrace, source: 'import_csv_mapping._read');
      _rows = const [];
      _error = e;
    }
    if (detectHeader) {
      _hasHeader =
          _rows.isNotEmpty &&
          csvRowLooksLikeHeader(_rows.first, _languages, widget.fields);
    }
    _remap();
  }

  void _remap() {
    final header = _hasHeader && _rows.isNotEmpty ? _rows.first : null;
    final auto = autoMapCsvColumns(
      header,
      _columnCount,
      _languages,
      widget.fields,
    );
    _columns = widget.textDocument && header != null
        ? textDocumentDefaultColumns(header, auto)
        : auto;
  }

  /// [csvColumnExamples] for the rows and header choice it was worked out
  /// from, so a change of mapping does not scan a large file again.
  (List<List<String>>, bool, List<List<String>>)? _examplesMemo;

  List<List<String>> _columnExamples(List<List<String>> dataRows) {
    if (_examplesMemo case (
      final rows,
      final hasHeader,
      final examples,
    ) when identical(rows, _rows) && hasHeader == _hasHeader) {
      return examples;
    }
    final examples = csvColumnExamples(dataRows, _columns.length);
    _examplesMemo = (_rows, _hasHeader, examples);
    return examples;
  }

  /// The rows that hold dances: past the header, and not blank.
  List<List<String>> get _dataRows => [
    for (final row in _hasHeader ? _rows.skip(1) : _rows)
      if (row.any((cell) => cell.trim().isNotEmpty)) row,
  ];

  String _columnName(AppLocalizations l10n, int i) {
    final name = _hasHeader && _rows.isNotEmpty && i < _rows.first.length
        ? _rows.first[i].trim()
        : '';
    return name.isEmpty ? l10n.importCsvColumnFallback(i + 1) : name;
  }

  bool get _titleChosen =>
      _columns.where((c) => c.target == CsvColumnTarget.title).length == 1;

  CsvValueVocabulary _vocabulary() => csvValueVocabulary(
    _languages,
    levels: widget.levels,
    dialects: ActiveDialectScope.maybeOf(context),
  );

  /// The rows, columns, header choice and UI language (whose labels a Type
  /// cell is read in) [_formAskedMemo] was worked out for.
  (List<List<String>>, List<CsvColumnMapping>, bool, Locale)? _formAskedFor;
  bool _formAskedMemo = true;

  /// Whether some row gives no type the import reads: no column is mapped to
  /// Type, or a row's Type is empty or unread (`Jig`). The type of such a
  /// dance is then asked for, as the import would otherwise make it a contra.
  bool _formAsked(List<List<String>> dataRows) {
    final locale = Localizations.localeOf(context);
    if (_formAskedFor
        case (final rows, final columns, final hasHeader, final memoLocale)
        when identical(rows, _rows) &&
            identical(columns, _columns) &&
            hasHeader == _hasHeader &&
            memoLocale == locale) {
      return _formAskedMemo;
    }
    final formColumns = [
      for (final (i, c) in _columns.indexed)
        if (c.target == CsvColumnTarget.form) i,
    ];
    _formAskedFor = (_rows, _columns, _hasHeader, locale);
    final vocab = _vocabulary();
    return _formAskedMemo =
        formColumns.isEmpty ||
        dataRows.any(
          (row) => !formColumns.any(
            (i) => i < row.length && csvFormOf(row[i], vocab) != null,
          ),
        );
  }

  void _continue(bool formAsked) {
    final mapping = CsvImportMapping(
      separator: _separator,
      hasHeader: _hasHeader,
      columns: _columns,
      vocabulary: _vocabulary(),
      existingFields: {for (final f in widget.fields) f.id: f},
      defaultForm: formAsked ? _defaultForm : null,
    );
    widget.onContinue(mapping);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fieldsById = {for (final f in widget.fields) f.id: f};
    final error = _error;
    final dataRows = _dataRows;
    final examples = _columnExamples(dataRows);
    final formAsked = _formAsked(dataRows);
    final formSettled = !formAsked || _defaultForm != null;
    return ListView(
      key: const ValueKey('csv-mapping'),
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          widget.textDocument
              ? l10n.importTextMapTitle
              : l10n.importCsvMapTitle,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          widget.textDocument
              ? l10n.importTextMapIntro
              : l10n.importCsvMapIntro,
        ),
        const SizedBox(height: AppSpacing.md),
        if (widget.textDocument && widget.danceLevels.length > 1)
          KeyedSubtree(
            key: ValueKey(_danceStartGeneration),
            child: AppDropdownField<int>(
              key: const ValueKey('text-dance-start'),
              value: widget.danceLevel,
              decoration: InputDecoration(
                labelText: l10n.importTextDanceStartLabel,
              ),
              entries: [
                for (final level in widget.danceLevels)
                  AppDropdownEntry(
                    value: level,
                    label: level == 0
                        ? l10n.importTextDanceStartBlankLine
                        : l10n.importTextDanceStartHeading('#' * level),
                  ),
              ],
              onChanged: (value) {
                if (widget.onDanceLevel?.call(value) ?? false) return;
                setState(() => _danceStartGeneration++);
              },
            ),
          ),
        if (!widget.textDocument) ...[
          AppDropdownField<String>(
            key: const ValueKey('csv-separator'),
            value: _separator,
            decoration: InputDecoration(
              labelText: l10n.importCsvSeparatorLabel,
            ),
            entries: [
              AppDropdownEntry(value: ',', label: l10n.importCsvSeparatorComma),
              AppDropdownEntry(
                value: ';',
                label: l10n.importCsvSeparatorSemicolon,
              ),
              AppDropdownEntry(value: '\t', label: l10n.importCsvSeparatorTab),
            ],
            onChanged: (value) {
              if (value == _separator) return;
              setState(() {
                _separator = value;
                _read(detectHeader: true);
              });
            },
          ),
          SwitchListTile(
            key: const ValueKey('csv-has-header'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.importCsvFirstRowHeader),
            value: _hasHeader,
            onChanged: error != null
                ? null
                : (value) => setState(() {
                    _hasHeader = value;
                    _remap();
                  }),
          ),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              csvReadFailureMessage(l10n, error),
              key: const ValueKey('csv-read-error'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          )
        else ...[
          if (dataRows.length > kCsvLargeBatchRows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                l10n.importCsvLargeBatch(dataRows.length),
                key: const ValueKey('csv-large-batch'),
              ),
            ),
          Text(l10n.importCsvPreviewHeading, style: theme.textTheme.titleSmall),
          for (var i = 0; i < _columns.length; i++)
            _ColumnRow(
              key: ValueKey('csv-column-row-$i'),
              index: i,
              name: _columnName(l10n, i),
              samples: i < examples.length ? examples[i] : const [],
              value: _columns[i],
              choices: [
                ...csvTargetChoices(widget.fields),
                CsvColumnMapping.labelledNotes,
                for (final type in CustomFieldType.values)
                  CsvColumnMapping.newCustomField(_columnName(l10n, i), type),
              ],
              labelOf: (m) => csvTargetLabel(l10n, m, fieldsById),
              onChanged: (m) => setState(() {
                final next = [..._columns];
                next[i] = m;
                _columns = next;
              }),
            ),
          const SizedBox(height: AppSpacing.md),
          // Some row gives no type: ask for the type of a dance that gives
          // none (one in a formation only English dances use, or stated
          // improper, is English whatever the answer).
          if (formAsked) ...[
            AppDropdownField<DanceForm?>(
              key: const ValueKey('csv-default-form'),
              value: _defaultForm,
              decoration: InputDecoration(
                labelText: l10n.importCsvDefaultFormLabel,
                hintText: l10n.importCsvDefaultFormHint,
              ),
              entries: [
                for (final form in DanceForm.values)
                  AppDropdownEntry(
                    key: ValueKey('csv-default-form-option-${form.name}'),
                    value: form,
                    label: danceFormLabel(l10n, form),
                  ),
              ],
              onChanged: (form) => setState(() => _defaultForm = form),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (dataRows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                l10n.importCsvNoRows,
                key: const ValueKey('csv-no-rows'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            )
          else if (!_titleChosen)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                l10n.importCsvNeedsTitle,
                key: const ValueKey('csv-needs-title'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            )
          else if (!formSettled)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                l10n.importCsvNeedsDefaultForm,
                key: const ValueKey('csv-needs-default-form'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                key: const ValueKey('csv-back'),
                onPressed: widget.onBack,
                child: Text(l10n.commonBack),
              ),
              FilledButton(
                key: const ValueKey('csv-continue'),
                onPressed: _titleChosen && formSettled && dataRows.isNotEmpty
                    ? () => _continue(formAsked)
                    : null,
                child: Text(l10n.importCsvContinue),
              ),
            ],
          ),
        ],
        if (error != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('csv-back'),
              onPressed: widget.onBack,
              child: Text(l10n.commonBack),
            ),
          ),
      ],
    );
  }
}

class _ColumnRow extends StatelessWidget {
  const _ColumnRow({
    super.key,
    required this.index,
    required this.name,
    required this.samples,
    required this.value,
    required this.choices,
    required this.labelOf,
    required this.onChanged,
  });

  final int index;
  final String name;
  final List<String> samples;
  final CsvColumnMapping value;
  final List<CsvColumnMapping> choices;
  final String Function(CsvColumnMapping) labelOf;
  final ValueChanged<CsvColumnMapping> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = choices.contains(value) ? value : CsvColumnMapping.ignore;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: theme.textTheme.labelLarge),
          if (samples.isNotEmpty)
            Text(
              key: ValueKey('csv-column-$index-example'),
              samples.map((s) => s.replaceAll('\n', ' / ')).join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          AppDropdownField<CsvColumnMapping>(
            key: ValueKey('csv-column-$index'),
            value: shown,
            // Some thirty targets, plus the caller's custom fields: typing
            // narrows them.
            filterable: true,
            entries: [
              for (final (j, c) in choices.indexed)
                AppDropdownEntry(
                  key: ValueKey('csv-column-$index-option-$j'),
                  value: c,
                  label: labelOf(c),
                ),
            ],
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
