// The three sample zines a first visit sees (ported from the demo's
// samples.js SAMPLE_SET and seedSamples). Pictures are generated, then
// stored exactly like user photos.

import '../../domain/core/config.dart';
import '../../domain/core/model.dart';
import '../../platform/images/images.dart';
import '../../platform/images/photo_import.dart';
import '../../platform/samples/sample_art.dart';
import '../repositories/zine_repository.dart';

class _Spec {
  const _Spec(this.name, this.format, this.paper, this.art, this.size, this.edit);
  final String name;
  final ZineFormat format;
  final Paper paper;
  final List<(SampleStyle, int)> art;
  final (int, int) size;
  final Page Function(int pageNumber, Page page) edit;
}

Page _p(int n, Page p, Map<int, Page Function(Page)> edits) => edits[n]?.call(p) ?? p;

final _set = [
  _Spec('Night Walks', ZineFormat.mini, Paper.a4, [
    (SampleStyle.night, 11),
    (SampleStyle.night, 23),
    (SampleStyle.dusk, 5),
    (SampleStyle.night, 41),
  ], (1100, 1550), (n, p) => _p(n, p, {
        3: (p) => p.copyWith(textMode: TextMode.caption, caption: 'Left the house at eleven. The street was quieter than my head.'),
        5: (p) => p.copyWith(
              textMode: TextMode.full,
              body:
                  'Some streets only make sense after dark. The bakery shutters are down, the bus stop glows like a small aquarium, and every lit window is a tiny stage. I walk until my thoughts get quiet enough to hear the city hum.',
            ),
        7: (p) => p.copyWith(textMode: TextMode.caption, caption: 'Home by one. Shoes off, head clear.'),
        8: (p) => p.copyWith(backMode: BackMode.text, backText: 'Printed on a Tuesday.'),
      })),
  _Spec('Soft Geometry', ZineFormat.booklet, Paper.a4, [
    (SampleStyle.riso, 3),
    (SampleStyle.riso, 17),
    (SampleStyle.riso, 29),
    (SampleStyle.riso, 8),
  ], (1700, 2400), (n, p) => _p(n, p, {
        3: (p) => p.copyWith(textMode: TextMode.caption, caption: 'Circles are squares that stopped worrying.'),
        5: (p) => p.copyWith(
              textMode: TextMode.full,
              body: 'A study in overlapping shapes. Pink over blue makes a colour that has no name yet. Yellow over everything makes it louder.',
            ),
        7: (p) => p.copyWith(textMode: TextMode.blank),
        8: (p) => p.copyWith(backMode: BackMode.blank),
      })),
  _Spec('Field Notes', ZineFormat.mini, Paper.letter, [
    (SampleStyle.botanic, 13),
    (SampleStyle.sea, 31),
    (SampleStyle.dusk, 19),
    (SampleStyle.botanic, 52),
  ], (1100, 1550), (n, p) => _p(n, p, {
        3: (p) => p.copyWith(
              textMode: TextMode.full,
              body: 'Morning: fog on the lower field, light like milk. Counted eleven kinds of green before breakfast.',
            ),
        5: (p) => p.copyWith(textMode: TextMode.caption, caption: 'The tide came in faster than the plan.'),
        7: (p) => p.copyWith(textMode: TextMode.caption, caption: 'Evening. The hills turn the colour of tea.'),
        8: (p) => p.copyWith(backMode: BackMode.text, backText: 'Made with paper, scissors and patience.'),
      })),
];

const _photoPages = [1, 2, 4, 6];

/// The sample names, in library order.
final sampleNames = [for (final s in _set) s.name];

/// Builds and stores the sample zines; returns them in library order.
Future<List<Zine>> seedSamples({
  required ZineRepository repo,
  required ImageStore images,
  required PhotoImporter importer,
  int Function()? now,
  void Function(double fraction)? onProgress,
  Set<String>? only,
}) async {
  final clock = now ?? () => DateTime.now().millisecondsSinceEpoch;
  final out = <Zine>[];
  final total = (only?.length ?? _set.length) * _photoPages.length;
  var step = 0;
  for (var si = 0; si < _set.length; si++) {
    final spec = _set[si];
    if (only != null && !only.contains(spec.name)) continue;
    final created = clock() - (_set.length - si) * 60000;
    final base = createZine(
      CreateZineOptions(format: spec.format, pageCount: 8, paper: spec.paper, name: spec.name),
      ModelDeps(now: () => created),
    );
    final pages = List<Page>.of(base.pages);
    for (var i = 0; i < _photoPages.length; i++) {
      final (style, seed) = spec.art[i];
      final art = await generateArt(style, spec.size.$1, spec.size.$2, seed);
      final rec = await importer.importImage(art, base.id);
      art.dispose();
      await images.putImage(rec);
      final n = _photoPages[i];
      pages[n - 1] = pages[n - 1].copyWith(photo: newPhoto(rec.id));
      onProgress?.call(++step / total);
    }
    for (var n = 1; n <= pages.length; n++) {
      pages[n - 1] = spec.edit(n, pages[n - 1]);
    }
    final zine = Zine(
      id: base.id,
      name: base.name,
      nameLinked: base.nameLinked,
      format: base.format,
      pageCount: base.pageCount,
      paper: base.paper,
      layout: base.layout,
      background: base.background,
      pages: pages,
      createdAt: created,
      updatedAt: created,
      sample: true,
    );
    await repo.put(zine);
    out.add(zine);
  }
  return out;
}
