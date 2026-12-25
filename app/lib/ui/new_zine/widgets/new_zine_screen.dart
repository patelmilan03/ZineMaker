// New zine: from photos, one of three starters, or empty pages (Penpot 16).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/starters.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/model.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/page_canvas.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import 'draft_screen.dart';

/// A starter as a mini-zine, to look at before it is made.
Zine starterZine(Starter s) =>
    startWith(createZine(CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: defaultPaper, name: s.title)), s);

class NewZineScreen extends ConsumerWidget {
  const NewZineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final previews = ref.read(appServicesProvider).previews;
    return ZmPaperScreen(title: 'New zine', children: [
      OptionCard(
        key: const Key('from-photos'),
        title: 'From my photos',
        text: 'Pick up to 8. Get a finished draft to change.',
        selected: true,
        leading: const _TwoPrints(),
        onTap: () async {
          final photos = await pickDraftPhotos(context, ref);
          if (photos != null && context.mounted) await openDraft(context, photos);
        },
      ),
      const SizedBox(height: 26),
      Text('What is it for?', style: zmH2),
      for (final s in starters)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: OptionCard(
            key: Key('starter-${s.id}'),
            title: s.name,
            text: s.about,
            selected: false,
            leading: SizedBox(width: 58, child: PageCanvas(zine: starterZine(s), page: 1, previews: previews)),
            onTap: () => openStarter(context, s),
          ),
        ),
      const SizedBox(height: 22),
      ZmButton(
        key: const Key('empty-pages'),
        label: 'Start with empty pages',
        kind: ZmButtonKind.secondary,
        wide: true,
        onPressed: () => openDetails(context),
      ),
    ]);
  }
}

/// Two of Staple's photos, one lying over the other.
class _TwoPrints extends StatelessWidget {
  const _TwoPrints();

  Widget _print(String name) => DecoratedBox(
        decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 5, offset: Offset(1, 2))]),
        child: Image.asset('assets/art/street.$name.webp', width: 42, height: 56, fit: BoxFit.cover, cacheWidth: 168, excludeFromSemantics: true),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 58,
        height: 82,
        child: Stack(children: [
          Positioned(left: 0, top: 0, child: _print('kite.sky')),
          Positioned(right: 0, bottom: 0, child: _print('chai.lemon')),
        ]),
      );
}
