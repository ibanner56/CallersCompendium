import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// ADR-010 §4.7: a borrowed figure's name and wording come from its home
/// form's dialect, its role terms from the dance's form's dialect. Shipped
/// dialects rename no figures, so each case uses custom dialects that do.
void main() {
  // A contra dialect with its own role terms, and an entry for ECD's mad robin
  // that the dialect editor could never write (it lists contra's figures
  // only), which an English dialect's name must replace.
  final contra = Dialect(
    name: 'Contra custom',
    roles: const {'role1': RoleTerm('lead'), 'role2': RoleTerm('follow')},
    moves: const {
      'promenade': 'parade',
      'ecd_mad_robin': 'contra robin',
      'ecd_cast': 'contra cast',
    },
    moveWordings: const {'ecd_cast': 'CONTRA {who} {move}'},
    moveWordingBranches: const {
      'promenade': {
        'ordinary': 'STROLL {who} {move} {direction} {where} {destination}',
        'singleFile': 'FILE {prefix} {move} {direction} {where} {destination}',
      },
    },
  );
  final ecd = Dialect(
    name: 'English custom',
    roles: const {'role1': RoleTerm('gent'), 'role2': RoleTerm('lady')},
    moves: const {'ecd_mad_robin': 'crazy robin', 'promenade': 'ecd parade'},
    moveWordings: const {'ecd_set': '{who} set prettily'},
    // A branch wording for an English figure: no shipped ECD movement has
    // branches, but the blend carries whatever the home dialect holds.
    moveWordingBranches: const {
      'ecd_set': {'ordinary': '{who} set'},
    },
  );
  Dialect home(DanceForm form) => switch (form) {
    DanceForm.contra => contra,
    DanceForm.ecd => ecd,
    DanceForm.square => Dialect.canonical,
  };

  group('withBorrowedWording', () {
    test('a contra dance takes an English figure\'s name and wording from '
        'the English dialect, and keeps its own role terms', () {
      final blended = withBorrowedWording(contra, DanceForm.contra, home);
      expect(blended.moves['ecd_mad_robin'], 'crazy robin');
      expect(blended.moveWordings['ecd_set'], '{who} set prettily');
      expect(blended.moveWordingBranches['ecd_set'], {'ordinary': '{who} set'});
      expect(blended.roles, contra.roles);
      expect(blended.dancers, contra.dancers);
      expect(blended.discouragedTerms, contra.discouragedTerms);
      expect(blended.name, contra.name);
    });

    test('an English dance takes a contra figure\'s name and branch wording '
        'from the contra dialect, and keeps its own role terms', () {
      final blended = withBorrowedWording(ecd, DanceForm.ecd, home);
      expect(blended.moves['promenade'], 'parade');
      expect(
        blended.moveWordingBranches['promenade'],
        contra.moveWordingBranches['promenade'],
      );
      expect(blended.roles, ecd.roles);
      expect(blended.name, ecd.name);
    });

    test(
      'a figure of the dance\'s own form keeps its own dialect\'s words',
      () {
        final inContra = withBorrowedWording(contra, DanceForm.contra, home);
        expect(inContra.moves['promenade'], 'parade');
        expect(
          inContra.moveWordingBranches['promenade'],
          contra.moveWordingBranches['promenade'],
        );
        final inEcd = withBorrowedWording(ecd, DanceForm.ecd, home);
        expect(inEcd.moves['ecd_mad_robin'], 'crazy robin');
        expect(inEcd.moveWordings['ecd_set'], '{who} set prettily');
      },
    );

    test('the own dialect\'s entry for another form\'s figure is replaced, '
        'or dropped when the home dialect has none', () {
      final blended = withBorrowedWording(contra, DanceForm.contra, home);
      // Replaced by the English dialect's name.
      expect(blended.moves['ecd_mad_robin'], 'crazy robin');
      // The English dialect names no cast: contra's entries go.
      expect(blended.moves.containsKey('ecd_cast'), isFalse);
      expect(blended.moveWordings.containsKey('ecd_cast'), isFalse);
      // And the reverse: ECD's entry for contra's promenade gives way.
      expect(
        withBorrowedWording(ecd, DanceForm.ecd, home).moves['promenade'],
        'parade',
      );
    });

    test('entries for the user\'s own figures, a custom line and figures '
        'every form shares are untouched', () {
      final userKey = userFigureKeyFor('u1');
      final own = contra.copyWith(
        moves: {
          ...contra.moves,
          userKey: 'my figure',
          customMoveId: 'my line',
          'stand_still': 'wait',
        },
        moveWordings: {...contra.moveWordings, userKey: '{who} my figure'},
      );
      final lender = ecd.copyWith(
        moves: {
          ...ecd.moves,
          userKey: 'their figure',
          customMoveId: 'their line',
          'stand_still': 'pause',
        },
        moveWordings: {...ecd.moveWordings, userKey: '{who} their figure'},
      );
      Dialect homes(DanceForm f) => f == DanceForm.ecd ? lender : own;
      final inContra = withBorrowedWording(own, DanceForm.contra, homes);
      expect(inContra.moves[userKey], 'my figure');
      expect(inContra.moves[customMoveId], 'my line');
      expect(inContra.moveWordings[userKey], '{who} my figure');
      // In an English dance a contra-keyed user figure, custom line and
      // stand still would read as contra's if they were judged by their
      // prefix alone; they stay the English dialect's.
      final inEcd = withBorrowedWording(lender, DanceForm.ecd, homes);
      expect(inEcd.moves[userKey], 'their figure');
      expect(inEcd.moves[customMoveId], 'their line');
      expect(inEcd.moves['stand_still'], 'pause');
      expect(inEcd.moveWordings[userKey], '{who} their figure');
    });

    test('a square dance takes a borrowed figure\'s name from its home '
        'dialect too, and keeps its own role terms (ADR-010 §9, the '
        'flip)', () {
      // [contra] stands in as the square dance's dialect here: its name for
      // ECD's mad robin gives way to the English dialect's.
      final blended = withBorrowedWording(contra, DanceForm.square, home);
      expect(blended.moves['ecd_mad_robin'], 'crazy robin');
      expect(blended.moveWordings['ecd_cast'], isNull);
      expect(blended.roles, contra.roles);
      // Before the flip a square dance borrowed nothing, and its dialect was
      // returned as it was.
      expect(
        identical(
          withBorrowedWording(
            contra,
            DanceForm.square,
            home,
            counterparts: FigureCounterparts(
              borrowingForms: {DanceForm.contra, DanceForm.ecd},
            ),
          ),
          contra,
        ),
        isTrue,
      );
    });

    test('a dialect the blend leaves alone is returned as it is', () {
      expect(
        identical(
          withBorrowedWording(
            Dialect.larksRobins,
            DanceForm.contra,
            (_) => Dialect.leadsFollows,
          ),
          Dialect.larksRobins,
        ),
        isTrue,
      );
    });
  });

  group('DialectsByForm', () {
    final byForm = DialectsByForm({
      DanceForm.contra: contra,
      DanceForm.ecd: ecd,
      DanceForm.square: contra,
    });

    test('forForm stays the dialect chosen; wordingFor blends', () {
      expect(identical(byForm.forForm(DanceForm.contra), contra), isTrue);
      expect(
        byForm.wordingFor(DanceForm.contra).moves['ecd_mad_robin'],
        'crazy robin',
      );
      expect(byForm.wordingFor(DanceForm.ecd).moves['promenade'], 'parade');
      // A square dance borrows too (the flip): its dialect, [contra] here,
      // names ECD's mad robin as the English dialect does.
      expect(
        byForm.wordingFor(DanceForm.square).moves['ecd_mad_robin'],
        'crazy robin',
      );
      expect(byForm.forForm(DanceForm.square), same(contra));
    });

    test('without a wording source, withForm changes the lender too', () {
      final changed = byForm.withForm(DanceForm.ecd, Dialect.canonical);
      expect(
        byForm.wordingFor(DanceForm.contra).moves['ecd_mad_robin'],
        'crazy robin',
      );
      expect(
        changed.wordingFor(DanceForm.contra).moves.containsKey('ecd_mad_robin'),
        isFalse,
      );
    });

    test('a wording source names borrowed figures in place of the forms\' '
        'own dialects (a program\'s pick by name)', () {
      // The program picked dialects that name nothing; the active ones do.
      final picked = DialectsByForm.all(Dialect.leadsFollows);
      final named = DialectsByForm({
        for (final f in DanceForm.values) f: Dialect.leadsFollows,
      }, byForm);
      expect(
        picked.wordingFor(DanceForm.contra).moves['ecd_mad_robin'],
        isNull,
      );
      final wording = named.wordingFor(DanceForm.contra);
      expect(wording.moves['ecd_mad_robin'], 'crazy robin');
      expect(wording.roles, Dialect.leadsFollows.roles);
      expect(named.forForm(DanceForm.contra), Dialect.leadsFollows);
      expect(named, isNot(picked));
      expect(
        named.withForm(DanceForm.ecd, Dialect.canonical).wordingSource,
        byForm,
      );
      expect(named.wordingWith(Dialect.canonical, DanceForm.contra).moves, {
        'ecd_mad_robin': 'crazy robin',
      });
    });
  });

  group('FigureRenderer', () {
    test('renders a borrowed English figure in the English dialect\'s words '
        'and the contra dialect\'s role terms', () {
      final renderer = FigureRenderer(
        shippedCounterparts.figureTaxonomy(DanceForm.contra),
      );
      final dialect = DialectsByForm({
        DanceForm.contra: contra,
        DanceForm.ecd: ecd,
      }).wordingFor(DanceForm.contra);
      expect(
        renderer.render(
          testFigure(
            move: 'ecd_set',
            params: {
              'who': ['role1s'],
              'beats': 4,
            },
          ),
          dialect,
        ),
        'leads set prettily',
      );
      expect(
        renderer.render(
          testFigure(move: 'ecd_mad_robin', params: {'beats': 8}),
          dialect,
        ),
        'crazy robin',
      );
    });

    test('renders a borrowed contra figure\'s branch wording in an English '
        'dance with the English dialect\'s role terms', () {
      final renderer = FigureRenderer(
        shippedCounterparts.figureTaxonomy(DanceForm.ecd),
      );
      final dialect = DialectsByForm({
        DanceForm.contra: contra,
        DanceForm.ecd: ecd,
      }).wordingFor(DanceForm.ecd);
      expect(
        renderer.render(
          testFigure(move: 'promenade', params: {'who': 'role1s', 'beats': 8}),
          dialect,
        ),
        'STROLL gents parade',
      );
    });
  });
}
