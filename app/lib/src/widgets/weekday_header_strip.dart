import 'package:material_ui/material_ui.dart';

import '../data/first_day_of_week_scope.dart';
import '../data/regional_formats.dart';
import '../theme/app_spacing.dart';

/// A "this week" header strip — the first real consumer of the
/// first-day-of-week preference (ROADMAP G.8): seven day cells for the
/// current week, column-ordered starting at the active
/// [FirstDayOfWeekScope] preference (falling back to the platform locale for
/// [FirstDayOfWeekPref.system] via [orderedWeekdays]). Today's cell is
/// highlighted; any date in [markedDates] shows a small dot — used by callers
/// to surface which days this week have content (e.g. a program event date).
///
/// Needs a bounded width (it measures its cells to choose between one row
/// and a 4 + 3 wrap) and can't sit under an intrinsic-size parent.
///
/// Purely presentational: the displayed week always centers on [now]
/// (defaults to [DateTime.now()]; overridable so tests don't depend on the
/// wall clock), and reading [FirstDayOfWeekScope.of] registers a rebuild
/// dependency, so this strip reorders live the moment the Settings control
/// changes the preference — no separate wiring needed.
class WeekdayHeaderStrip extends StatelessWidget {
  const WeekdayHeaderStrip({super.key, this.markedDates = const {}, this.now});

  /// Calendar dates (day-precision; time-of-day is ignored) that should show a
  /// marker dot.
  final Set<DateTime> markedDates;

  /// Overrides "today" for the displayed week. Defaults to [DateTime.now()].
  final DateTime? now;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final pref = FirstDayOfWeekScope.of(context);
    final order = orderedWeekdays(pref, material);
    final today = _dateOnly(now ?? DateTime.now());
    // Walk back from today to this ordered week's first day. DateTime weekday
    // is Mon=1…Sun=7; mod 7 keeps the offset in [0, 6] regardless of which
    // weekday `order.first` is.
    final daysBack = (today.weekday - order.first) % 7;
    // Normalize once per build so each cell's membership check below is an
    // O(1) set lookup instead of an O(N) scan of `markedDates` per cell.
    final normalizedMarked = markedDates.map(_dateOnly).toSet();
    // Compute each cell's date exactly once and reuse it for both the
    // `isToday` and `isMarked` checks below. Each is built from date parts
    // (the constructor carries an out-of-range day into the next or previous
    // month), so a week that spans a clock change still has seven calendar
    // days: adding 24-hour `Duration`s to a local midnight lands an hour off
    // across one (#3155), skipping a date or repeating one.
    final cellDates = List<DateTime>.generate(
      7,
      (i) => DateTime(today.year, today.month, today.day - daysBack + i),
    );

    final cells = [
      for (var i = 0; i < 7; i++)
        _DayCell(
          // narrowWeekdays is Sunday-first (index 0); DateTime.sunday is 7,
          // so `% 7` maps Mon..Sat (1..6) to themselves and Sun (7) to 0.
          label: material.narrowWeekdays[order[i] % 7],
          date: cellDates[i],
          isToday: _isSameDay(cellDates[i], today),
          isMarked: normalizedMarked.contains(cellDates[i]),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Seven grown badges that don't fit one row go to a 4 + 3 grid,
        // decided from measured widths, not a fixed text scale. At the
        // default size this is the single row it always was; at larger sizes
        // it stays one row while seven measured cells fit the width (at 2x a
        // 288 dp pane already wraps a week containing "28").
        var widest = 0.0;
        for (final d in cellDates) {
          final w = _DateBadge.measure(context, d).width;
          if (w > widest) widest = w;
        }
        // The weekday letter must fit its column too (some locales' "narrow"
        // names are longer than one character).
        final labelStyle = Theme.of(context).textTheme.labelSmall;
        for (var i = 0; i < 7; i++) {
          final painter = TextPainter(
            text: TextSpan(
              text: material.narrowWeekdays[order[i] % 7],
              style: labelStyle,
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          if (painter.width > widest) widest = painter.width;
          painter.dispose();
        }
        final fits =
            !constraints.hasBoundedWidth || widest * 7 <= constraints.maxWidth;
        if (fits) {
          return Row(
            key: const ValueKey('weekday-header-strip'),
            children: [for (final c in cells) Expanded(child: c)],
          );
        }
        return Column(
          key: const ValueKey('weekday-header-strip'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [for (final c in cells.take(4)) Expanded(child: c)]),
            const SizedBox(height: AppSpacing.xxs),
            Row(
              children: [
                for (final c in cells.skip(4)) Expanded(child: c),
                const Spacer(),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.label,
    required this.date,
    required this.isToday,
    required this.isMarked,
  });

  final String label;
  final DateTime date;
  final bool isToday;
  final bool isMarked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = isToday
        ? theme.colorScheme.onPrimary
        : theme.colorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        _DateBadge(date: date, isToday: isToday, foreground: foreground),
        const SizedBox(height: 2),
        SizedBox(
          height: 6,
          width: 6,
          child: isMarked
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary,
                    shape: BoxShape.circle,
                  ),
                )
              : null,
        ),
      ],
    );
  }
}

/// Today's 28 dp circle, grown with the text size.
///
/// The number is measured with the user's text scale, and the badge is never
/// smaller than [minSide] (so at the default size it is the same 28 dp circle
/// as before). Its height follows the text's height; it stays a circle unless
/// the number plus [_hPadding] on each side is wider than that, and only then
/// becomes a pill. The text never wraps.
class _DateBadge extends StatelessWidget {
  const _DateBadge({
    required this.date,
    required this.isToday,
    required this.foreground,
  });

  final DateTime date;
  final bool isToday;
  final Color foreground;

  static const double minSide = 28;
  static const double _hPadding = 4;

  /// The badge's size for [date] at the current text scale.
  static Size measure(BuildContext context, DateTime date) {
    final painter = TextPainter(
      text: TextSpan(
        text: '${date.day}',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final textWidth = painter.width;
    final textHeight = painter.height;
    painter.dispose();
    final height = textHeight > minSide ? textHeight : minSide;
    final naturalWidth = textWidth + 2 * _hPadding;
    return Size(naturalWidth > height ? naturalWidth : height, height);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = measure(context, date);
    final width = size.width;
    final height = size.height;
    final style = theme.textTheme.bodyMedium?.copyWith(color: foreground);
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: isToday
          ? ShapeDecoration(
              color: theme.colorScheme.primary,
              shape: const StadiumBorder(),
            )
          : null,
      child: Text('${date.day}', maxLines: 1, softWrap: false, style: style),
    );
  }
}
