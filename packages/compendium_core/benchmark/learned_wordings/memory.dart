// How much memory a `LearnedWordings` holds, after a collection. From
// `packages/compendium_core/`:
//
//     dart run --observe=0 benchmark/learned_wordings/memory.dart <kind> <lessons>
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:isolate';

import 'package:compendium_core/compendium_core.dart';

import 'corpus.dart';

Future<double> heapInKb() async {
  final uri = (await Service.getInfo()).serverUri!;
  final client = HttpClient()..findProxy = (_) => 'DIRECT';
  final id = Service.getIsolateId(Isolate.current)!;
  final request = await client.getUrl(
    uri.resolve('getAllocationProfile?isolateId=$id&gc=true'),
  );
  final body = await utf8.decodeStream(await request.close());
  client.close();
  final result = (jsonDecode(body) as Map)['result'] as Map;
  return ((result['memoryUsage'] as Map)['heapUsage'] as int) / 1024;
}

Future<void> main(List<String> arguments) async {
  final kind = arguments[0];
  final size = int.parse(arguments[1]);
  final corpus = Corpus(7);
  final templates = kind == 'alike'
      ? corpus.alike(44)
      : corpus.varied(size ~/ 3 + 1);
  final items = corpus.lessons(templates, size);
  final lines = [for (var i = 0; i < 200; i++) corpus.line(templates)];
  LearnedWordings build() => LearnedWordings([
    for (final item in items)
      WordingLesson(
        id: item.id,
        text: item.text,
        figures: item.figures,
        exactOnly: item.exactOnly,
      ),
  ], taxonomy: taxonomy);
  void read(LearnedWordings wordings) {
    for (final line in lines) {
      wordings.resolve(
        line,
        dialect: dialect,
        builtIn: (text) => parseFreeTextFigureEntry(
          text,
          taxonomy: taxonomy,
          danceForm: DanceForm.contra,
          dialect: dialect,
        ),
      );
    }
  }

  // What is kept for the taxonomy, and is not each one's own.
  read(build());
  await heapInKb();
  final before = await heapInKb();
  final held = [for (var i = 0; i < 4; i++) build()];
  final built = await heapInKb();
  held.forEach(read);
  final used = await heapInKb();
  stdout.writeln(
    '$kind $size: ${((built - before) / held.length).round()} KB each once '
    'built, ${((used - before) / held.length).round()} KB after 200 lines',
  );
  final own = OwnReadings();
  final many = {for (var i = 0; i < 1000; i++) '${corpus.line(templates)} $i'};
  final beforeOwn = await heapInKb();
  for (final line in many) {
    own.of(
      line,
      taxonomy: taxonomy,
      dialect: dialect,
      meter: null,
      timing: null,
      startBeat: 0,
      counterparts: null,
    );
  }
  final afterOwn = await heapInKb();
  stdout.writeln(
    'the app\'s own readings of 1000 lines: '
    '${(afterOwn - beforeOwn).round()} KB',
  );
  // So that they are still held above.
  stdout.writeln('(${held.length + own.limit + many.length})');
  exit(0);
}
