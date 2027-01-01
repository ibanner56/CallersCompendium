import 'package:compendium_core/compendium_core.dart' show DanceForm;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/unread_lines_review.dart';
import '../search/facet_labels.dart' show danceFormLabel;
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../widgets/app_bar_text_action.dart';
import 'explain_line_screen.dart';

/// Asks whether the caller wants to go through the lines of [review], and shows
/// them ([UnreadLinesScreen]) only if they do (ADR-015 §8, question 5). Does
/// nothing when it has none.
///
/// It takes the [navigator] rather than a context, since the screen that has the
/// lines may be gone by now, as an import's is once it is done. [inDance] is what a
/// line goes by in the dance being edited, if any.
Future<void> offerUnreadLines(
  NavigatorState navigator,
  UnreadLinesReview review, {
  LineInDance? Function(UnreadLine line)? inDance,
}) async {
  final count = review.remaining.length;
  if (count == 0) return;
  final context = navigator.context;
  final l10n = AppLocalizations.of(context);
  final wanted = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('unread-lines-ask'),
      scrollable: true,
      title: Text(l10n.unreadLinesAskTitle(count)),
      content: Text(l10n.unreadLinesAskBody(count)),
      actions: [
        TextButton(
          key: const ValueKey('unread-lines-not-now'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.unreadLinesAskNotNow),
        ),
        FilledButton(
          key: const ValueKey('unread-lines-review'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.unreadLinesAskReview),
        ),
      ],
    ),
    animationStyle: AppMotion.styleFor(context),
  );
  if (wanted != true || !navigator.mounted) return;
  await navigator.push<void>(
    MaterialPageRoute(
      builder: (_) => UnreadLinesScreen(review: review, inDance: inDance),
    ),
  );
}

/// The lines that the app could not read (ADR-015), the commonest first, to
/// choose the figure each one means. Each is the caller's to leave: they come and
/// go as they like, and what is left stays as text.
class UnreadLinesScreen extends StatefulWidget {
  const UnreadLinesScreen({super.key, required this.review, this.inDance});

  final UnreadLinesReview review;

  /// What a line goes by in the dance being edited, or null with none.
  final LineInDance? Function(UnreadLine line)? inDance;

  @override
  State<UnreadLinesScreen> createState() => _UnreadLinesScreenState();
}

class _UnreadLinesScreenState extends State<UnreadLinesScreen> {
  UnreadLinesReview get _review => widget.review;

  /// Whether to say which form's dances each line is in.
  late final bool _formShown =
      {for (final line in _review.remaining) line.form}.length > 1;

  final Map<(DanceForm, String), FocusNode> _focus = {};

  FocusNode _focusOf(UnreadLine line) =>
      _focus[(line.form, line.text)] ??= FocusNode();

  @override
  void dispose() {
    for (final node in _focus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Closes the list once nothing is left to choose.
  void _closeIfDone() {
    if (!mounted || _review.remaining.isNotEmpty) return;
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  /// [line] as the caller writes it.
  String _shown(UnreadLine line) =>
      lineAsWritten(context, line.text, line.form);

  Future<void> _explain(UnreadLine line) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final shown = _shown(line);
    final guess = _review.guessFor(line);
    final rule = _review.lessons.lessonFor(line.text, line.form);
    final answer = await explainLineOfNoDance(
      context,
      line.text,
      form: line.form,
      guess: guess?.figures ?? const [],
      guessTaught: guess?.taught ?? const {},
      leftOpen: guess?.unstated ?? const [],
      isExisting: rule != null,
      exactOnly: rule?.exactOnly ?? false,
      isSide: _review.isSide?.call(line) ?? false,
      inDance: widget.inDance?.call(line),
      lessons: _review.lessonsFor(line.form),
    );
    if (answer == null) {
      // An answer given before may have read the last lines in the meantime.
      _closeIfDone();
      return;
    }
    final at = _review.remaining.indexOf(line);
    final (:kept, :others) = await _review.answer(
      line,
      answer.figures,
      exactOnly: answer.exactOnly,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            lessonKeptMessage(l10n, kept, shown, isPlaced: true),
            if (others > 0) l10n.unreadLinesAlsoRead(others),
          ].join(' '),
        ),
      ),
    );
    if (!mounted) return;
    final left = _review.remaining;
    // The answered line took the focus with it, so the one now in its place has
    // it, unless the caller has opened another line by now.
    if (left.isNotEmpty &&
        (ModalRoute.of(context)?.isCurrent ?? false) &&
        FocusManager.instance.primaryFocus is FocusScopeNode) {
      _focusOf(left[at.clamp(0, left.length - 1)]).requestFocus();
    }
    _closeIfDone();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.unreadLinesTitle),
        actions: [
          AppBarTextAction(
            key: const ValueKey('unread-lines-done'),
            label: l10n.commonDone,
            icon: Icons.check,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _review,
        builder: (context, _) {
          final lines = _review.remaining;
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            itemCount: lines.length + 1,
            itemBuilder: (context, i) => i == 0
                ? Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      l10n.unreadLinesIntro,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : _row(l10n, lines[i - 1]),
          );
        },
      ),
    );
  }

  Widget _row(AppLocalizations l10n, UnreadLine line) {
    final about = [
      if (line.times > 1) l10n.unreadLinesTimes(line.times),
      if (_formShown) danceFormLabel(l10n, line.form),
    ].join(l10n.commonListSeparator);
    return ListTile(
      key: ValueKey('unread-line-${line.form.name}-${line.text}'),
      focusNode: _focusOf(line),
      title: Text(_shown(line)),
      subtitle: about.isEmpty ? null : Text(about),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _explain(line),
    );
  }
}
