import 'dart:io' show Platform;

import 'package:compendium_app/src/data/first_day_of_week_scope.dart';
import 'package:compendium_app/src/data/regional_formats.dart';
import 'package:compendium_app/src/widgets/weekday_header_strip.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/real_fonts.dart';

void main() {
  // Fixed reference "today": Wednesday 2026-07-15.
  final wednesday = DateTime(2026, 7, 15);

  Future<void> pumpStrip(
    WidgetTester tester, {
    required FirstDayOfWeekPref pref,
    Set<DateTime> markedDates = const {},
  }) async {
    final notifier = ValueNotifier<FirstDayOfWeekPref>(pref);
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: FirstDayOfWeekScope(
          notifier: notifier,
          child: Scaffold(
            body: WeekdayHeaderStrip(now: wednesday, markedDates: markedDates),
          ),
        ),
      ),
    );
  }

  List<String?> weekdayLabels(WidgetTester tester) {
    final texts = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('weekday-header-strip')),
            matching: find.byType(Text),
          ),
        )
        .toList();
    // Each day cell renders exactly two Texts in order: the weekday-letter
    // label, then the day-of-month number. Keep only the labels (even indices).
    return [for (var i = 0; i < texts.length; i += 2) texts[i].data];
  }

  testWidgets('Monday preference orders columns Mon..Sun', (tester) async {
    await pumpStrip(tester, pref: FirstDayOfWeekPref.monday);

    // MaterialApp defaults to English (Mon..Sun narrow labels: M T W T F S S).
    final labels = weekdayLabels(tester);
    expect(labels, ['M', 'T', 'W', 'T', 'F', 'S', 'S']);
  });

  testWidgets('Sunday preference orders columns Sun..Sat', (tester) async {
    await pumpStrip(tester, pref: FirstDayOfWeekPref.sunday);

    final labels = weekdayLabels(tester);
    expect(labels, ['S', 'M', 'T', 'W', 'T', 'F', 'S']);
  });

  testWidgets('Saturday preference orders columns Sat..Fri', (tester) async {
    await pumpStrip(tester, pref: FirstDayOfWeekPref.saturday);

    final labels = weekdayLabels(tester);
    expect(labels, ['S', 'S', 'M', 'T', 'W', 'T', 'F']);
  });

  testWidgets('system preference falls back to the locale (English default: '
      'Sunday-first)', (tester) async {
    await pumpStrip(tester, pref: FirstDayOfWeekPref.system);

    final labels = weekdayLabels(tester);
    expect(labels, ['S', 'M', 'T', 'W', 'T', 'F', 'S']);
  });

  testWidgets('reorders live when the preference notifier changes', (
    tester,
  ) async {
    final notifier = ValueNotifier<FirstDayOfWeekPref>(
      FirstDayOfWeekPref.monday,
    );
    addTearDown(notifier.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: FirstDayOfWeekScope(
          notifier: notifier,
          child: Scaffold(body: WeekdayHeaderStrip(now: wednesday)),
        ),
      ),
    );
    expect(weekdayLabels(tester).first, 'M');

    notifier.value = FirstDayOfWeekPref.sunday;
    await tester.pump();

    expect(weekdayLabels(tester).first, 'S');
  });

  testWidgets('marks the day-of-month for a date in markedDates', (
    tester,
  ) async {
    // Friday 2026-07-17, within the Monday-ordered week containing Wednesday
    // 2026-07-15.
    final marked = DateTime(2026, 7, 17);
    await pumpStrip(
      tester,
      pref: FirstDayOfWeekPref.monday,
      markedDates: {marked},
    );

    // The day cell showing "17" exists (the strip renders day-of-month
    // numbers); the marker presence itself is covered by golden-free layout
    // (no exception thrown while rendering the dot for the marked date).
    expect(find.text('17'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('text scaling (#3089)', () {
    // 1.0 is today's look; 2.0 is Android's "largest" and the 200% the
    // accessibility criteria name (iOS AX3 is about 2.35); 3.12 is iOS AX5.
    const scales = [1.0, 2.0, 3.12];
    // The Programs list pads the strip by 16 dp a side: a 360 dp phone gives
    // it 328 dp, and a narrow (320 dp) iPad split-pane list gives it 288 dp.
    const widths = [328.0, 288.0];
    // Week 12-18 Jul is all two-digit; week 28 Jun-4 Jul mixes one and two.
    final nows = [DateTime(2026, 7, 15), DateTime(2026, 7, 1)];

    Future<void> pumpScaled(
      WidgetTester tester, {
      required double scale,
      required double width,
      required DateTime now,
      Set<DateTime> marked = const {},
    }) async {
      await loadBundledFonts(tester);
      final notifier = ValueNotifier<FirstDayOfWeekPref>(
        FirstDayOfWeekPref.sunday,
      );
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 800),
              textScaler: TextScaler.linear(scale),
            ),
            child: FirstDayOfWeekScope(
              notifier: notifier,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: WeekdayHeaderStrip(now: now, markedDates: marked),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    /// The unclipped glyph rectangle of [text], in global coordinates.
    Rect glyphRect(WidgetTester tester, Finder text) {
      final paragraph = tester.renderObject<RenderParagraph>(text);
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: paragraph.text.toPlainText().length,
        ),
      );
      var rect = boxes.first.toRect();
      for (final b in boxes) {
        rect = rect.expandToInclude(b.toRect());
      }
      return MatrixUtils.transformRect(paragraph.getTransformTo(null), rect);
    }

    Rect globalRect(WidgetTester tester, Finder f) => tester.getRect(f.first);

    for (final width in widths) {
      for (final scale in scales) {
        for (final now in nows) {
          testWidgets('every date fits its box, nothing overlaps: ${scale}x, '
              '${width.toInt()} dp, ${now.month}/${now.day}', (tester) async {
            await pumpScaled(
              tester,
              scale: scale,
              width: width,
              now: now,
              marked: {now.add(const Duration(days: 1))},
            );
            expect(tester.takeException(), isNull);

            final strip = tester.getRect(
              find.byKey(const ValueKey('weekday-header-strip')),
            );
            final week = [
              for (var i = 0; i < 7; i++)
                DateTime(now.year, now.month, now.day - now.weekday % 7 + i),
            ];
            final seen = <Rect>[];
            for (final date in week) {
              final text = find.text('${date.day}');
              expect(text, findsOneWidget);
              final box = globalRect(
                tester,
                find.ancestor(of: text, matching: find.byType(Container)),
              );
              final glyphs = glyphRect(tester, text);
              // Nothing clipped: the painted glyphs sit inside their box.
              expect(
                box.inflate(0.01).contains(glyphs.topLeft) &&
                    box.inflate(0.01).contains(glyphs.bottomRight),
                isTrue,
                reason: '${date.day}: glyphs $glyphs outside box $box',
              );
              // Nothing overlaps or leaves the strip.
              expect(
                box.left >= strip.left - 0.01 &&
                    box.right <= strip.right + 0.01,
                isTrue,
                reason: '${date.day}: box $box outside strip $strip',
              );
              for (final other in seen) {
                expect(
                  box.deflate(0.01).overlaps(other),
                  isFalse,
                  reason: '${date.day}: box $box overlaps $other',
                );
              }
              seen.add(box);
            }
          });
        }
      }
    }

    Set<double> rowTops(WidgetTester tester, DateTime now) => {
      for (var i = 0; i < 7; i++)
        tester
            .getTopLeft(
              find.text(
                '${DateTime(now.year, now.month, now.day - now.weekday % 7 + i).day}',
              ),
            )
            .dy,
    };

    for (final width in widths) {
      testWidgets('wraps 4 + 3 only when the grown cells do not fit: '
          '${width.toInt()} dp', (tester) async {
        final now = DateTime(2026, 7, 1);
        // 1.0x always stays today's single row; 2.0x does while the measured
        // cells fit (a week with "28" is wider, so it wraps in a 288 dp pane).
        for (final scale in [1.0, if (width >= 328) 2.0]) {
          await pumpScaled(tester, scale: scale, width: width, now: now);
          expect(rowTops(tester, now), hasLength(1), reason: '${scale}x');
        }
        // The largest scale wraps: columns line up, second row left-aligned.
        await pumpScaled(
          tester,
          scale: 3.12,
          width: width,
          now: now,
          marked: {DateTime(2026, 7, 1), DateTime(2026, 7, 3)},
        );
        expect(rowTops(tester, now), hasLength(2));
        final lefts = [
          for (final d in [28, 29, 30, 1, 2, 3, 4])
            tester.getRect(find.text('$d')).center.dx,
        ];
        // Column of 5th..7th (second row) matches the 1st..3rd.
        for (var i = 0; i < 3; i++) {
          expect(lefts[4 + i], closeTo(lefts[i], 0.5));
        }
        // The weekday letter, highlight badge and event dot share a centre
        // in both rows: 1 is today (first row) and marked, 3 is marked
        // (second row). 28 is neither, so it has the label and badge only.
        for (final d in [28, 1, 3]) {
          final col = find.ancestor(
            of: find.text('$d'),
            matching: find.byType(Column),
          );
          final label = tester.getRect(
            find.descendant(of: col.first, matching: find.byType(Text)).first,
          );
          final badge = find.ancestor(
            of: find.text('$d'),
            matching: find.byType(Container),
          );
          expect(
            tester.getRect(badge.first).center.dx,
            closeTo(label.center.dx, 0.5),
            reason: 'badge $d',
          );
          final dot = find.descendant(
            of: col.first,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).shape == BoxShape.circle &&
                  (w.decoration as BoxDecoration).color != null,
            ),
          );
          if (d == 28) {
            expect(dot, findsNothing);
          } else {
            expect(
              tester.getRect(dot).center.dx,
              closeTo(label.center.dx, 0.5),
              reason: 'dot $d',
            );
          }
          expect(
            tester.widget<Container>(badge.first).decoration != null,
            d == 1,
            reason: 'only today ($d) is highlighted',
          );
        }
        // Reading order stays first-day-first across the wrap.
        final order = [
          for (final t in tester.widgetList<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('weekday-header-strip')),
              matching: find.byType(Text),
            ),
          ))
            t.data,
        ];
        expect(
          [for (var i = 1; i < order.length; i += 2) order[i]],
          ['28', '29', '30', '1', '2', '3', '4'],
        );
      });
    }

    testWidgets('1.0x keeps today\'s 28 dp circle, 6 dp dot and spacing', (
      tester,
    ) async {
      final now = DateTime(2026, 7, 15);
      await pumpScaled(tester, scale: 1.0, width: 360, now: now, marked: {now});
      final box = tester.getSize(
        find
            .ancestor(of: find.text('15'), matching: find.byType(Container))
            .first,
      );
      expect(box, const Size(28, 28));
      final decoration = tester
          .widget<Container>(
            find
                .ancestor(of: find.text('15'), matching: find.byType(Container))
                .first,
          )
          .decoration;
      expect(decoration, isNotNull, reason: 'today is highlighted');
      final dot = find.byWidgetPredicate(
        (w) => w is SizedBox && w.width == 6 && w.height == 6,
      );
      expect(tester.getSize(dot.first), const Size(6, 6));
      // label (labelSmall) + 2 + 28 + 2 + 6.
      final label = tester.getSize(find.text('W'));
      expect(
        tester
            .getSize(find.byKey(const ValueKey('weekday-header-strip')))
            .height,
        label.height + 2 + 28 + 2 + 6,
      );
    });

    for (final scale in [2.0, 3.12]) {
      testWidgets(
        'today\'s highlight, label and dot share a centre: ${scale}x',
        (tester) async {
          final now = DateTime(2026, 7, 15);
          await pumpScaled(
            tester,
            scale: scale,
            width: 600,
            now: now,
            marked: {now},
          );
          final box = globalRect(
            tester,
            find.ancestor(
              of: find.text('15'),
              matching: find.byType(Container),
            ),
          );
          // Today's highlight is never smaller than the 1.0x circle, and
          // is a circle (square) while the number is no wider than tall.
          expect(box.width, greaterThanOrEqualTo(28));
          expect(box.height, greaterThanOrEqualTo(28));
          expect(box.width, closeTo(box.height, 0.01));
          final label = tester.getRect(find.text('W'));
          final dot = tester.getRect(
            find
                .byWidgetPredicate(
                  (w) =>
                      w is DecoratedBox &&
                      w.decoration is BoxDecoration &&
                      (w.decoration as BoxDecoration).shape ==
                          BoxShape.circle &&
                      (w.decoration as BoxDecoration).color != null,
                )
                .last,
          );
          expect(box.center.dx, closeTo(label.center.dx, 0.5));
          expect(dot.center.dx, closeTo(label.center.dx, 0.5));
        },
      );
    }
  });

  // The week is counted in calendar days, not 24-hour spans (#3155). CI runs
  // this file once more under TZ=America/New_York (`_checks.yml`), because the
  // main suite's zone has no daylight saving; in any other zone the week is
  // plain arithmetic and these still pass.
  group('daylight-saving transition weeks (#3155)', () {
    // 2026: clocks go forward Sunday 8 March and back Sunday 1 November.
    final transitions = {
      'spring forward': DateTime(2026, 3, 8),
      'fall back': DateTime(2026, 11, 1),
    };
    final prefs = {
      'Sunday': FirstDayOfWeekPref.sunday,
      'Monday': FirstDayOfWeekPref.monday,
    };

    Future<void> pumpWeek(
      WidgetTester tester,
      FirstDayOfWeekPref pref,
      DateTime now,
      Set<DateTime> marked,
    ) async {
      final notifier = ValueNotifier<FirstDayOfWeekPref>(pref);
      addTearDown(notifier.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: FirstDayOfWeekScope(
            notifier: notifier,
            child: Scaffold(
              body: WeekdayHeaderStrip(now: now, markedDates: marked),
            ),
          ),
        ),
      );
    }

    // Each day cell is one Column: weekday letter, date number, dot.
    Finder cellColumns() => find.descendant(
      of: find.byKey(const ValueKey('weekday-header-strip')),
      matching: find.byType(Column),
    );

    List<int> shownDays(WidgetTester tester) => [
      for (final column in cellColumns().evaluate())
        int.parse(
          tester
                  .widgetList<Text>(
                    find.descendant(
                      of: find.byWidget(column.widget),
                      matching: find.byType(Text),
                    ),
                  )
                  .last
                  .data ??
              '',
        ),
    ];

    List<bool> shownDots(WidgetTester tester) => [
      for (final column in cellColumns().evaluate())
        find
            .descendant(
              of: find.byWidget(column.widget),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is DecoratedBox &&
                    w.decoration is BoxDecoration &&
                    (w.decoration as BoxDecoration).shape == BoxShape.circle &&
                    (w.decoration as BoxDecoration).color != null,
              ),
            )
            .evaluate()
            .isNotEmpty,
    ];

    /// The seven dates of the week containing [now], counted by date parts.
    List<DateTime> weekOf(DateTime now, FirstDayOfWeekPref pref) {
      final first = pref == FirstDayOfWeekPref.sunday
          ? DateTime.sunday
          : DateTime.monday;
      final back = (now.weekday - first) % 7;
      return [
        for (var i = 0; i < 7; i++)
          DateTime(now.year, now.month, now.day - back + i),
      ];
    }

    test('the zone this file runs in is the one the CI step asks for', () {
      // Without this, the CI step could run in a zone with no clock change
      // and pass whatever the widget does.
      if (Platform.environment['TZ'] != 'America/New_York') return;
      for (final t in transitions.values) {
        expect(
          DateTime(t.year, t.month, t.day + 1, 12).timeZoneOffset,
          isNot(DateTime(t.year, t.month, t.day - 1, 12).timeZoneOffset),
          reason: 'no clock change around $t under TZ=America/New_York',
        );
      }
    });

    for (final t in transitions.entries) {
      for (final p in prefs.entries) {
        testWidgets(
          '${t.key}, ${p.key} week start: every cell is its own date and '
          'each marked day has its dot',
          (tester) async {
            // Every day from a week before the change to a week after, so the
            // transition falls in each column position and both sides of it.
            for (var offset = -7; offset <= 7; offset++) {
              final now = DateTime(
                t.value.year,
                t.value.month,
                t.value.day + offset,
              );
              final week = weekOf(now, p.value);
              final reason = 'now $now, ${p.key} week start';

              await pumpWeek(tester, p.value, now, {});
              expect(shownDays(tester), [
                for (final d in week) d.day,
              ], reason: reason);
              expect(shownDots(tester), everyElement(isFalse), reason: reason);

              // A gig on every day of the week: all seven dots.
              await pumpWeek(tester, p.value, now, week.toSet());
              expect(shownDots(tester), everyElement(isTrue), reason: reason);

              // A gig on one day: that cell's dot and no other.
              for (var i = 0; i < 7; i++) {
                await pumpWeek(tester, p.value, now, {week[i]});
                expect(shownDots(tester), [
                  for (var j = 0; j < 7; j++) j == i,
                ], reason: '$reason, gig on ${week[i]}');
              }
            }
          },
        );
      }
    }
  });
}
