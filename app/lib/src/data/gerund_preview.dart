import 'package:compendium_core/compendium_core.dart';

/// How [figure] reads in [dialect] as a figure that says how another one is
/// danced (#2996): the child of a short figure of [renderer]'s form, such as
/// "ones lead up, neighbor turning single".
String gerundPreview(FigureRenderer renderer, Figure figure, Dialect dialect) =>
    renderer.render(
      Figure.modifier(
        figures: [
          switch (renderer.taxonomy.form) {
            DanceForm.ecd => Figure(
              move: 'ecd_lead',
              params: const {
                'who': ['ones'],
                'where': 'up',
              },
            ),
            DanceForm.square => Figure(move: 'sq_swing'),
            DanceForm.contra => Figure(
              move: 'swing',
              params: const {'who': 'partners'},
            ),
          },
          figure,
        ],
        beats: 8,
      ),
      dialect,
    );
