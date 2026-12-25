// Search by name: the field stays above the keyboard, matches stack on top.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/model.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import 'zine_object.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider).requireValue;
    final previews = ref.read(appServicesProvider).previews;
    final q = _text.text.trim().toLowerCase();
    final found = [
      for (final z in lib.zines.reversed)
        if (z.name.toLowerCase().contains(q)) z,
    ];
    void open(Zine z) => Navigator.pop(context, z.id);
    return Scaffold(
      body: ZmBackground(
        child: Column(children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: found.isEmpty
                  ? Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(padding: const EdgeInsets.all(18), child: Text('No zine is called “${_text.text.trim()}”.', style: zmTitle)),
                    )
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                      itemCount: found.length,
                      itemBuilder: (context, i) {
                        final z = found[i];
                        final s = zinePageSize(z);
                        return Semantics(
                          button: true,
                          label: 'Open ${z.name}, ${zineSummary(z)}',
                          excludeSemantics: true,
                          onTap: () => open(z),
                          child: InkWell(
                            onTap: () => open(z),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(children: [
                                SizedBox(
                                  width: 78 * s.widthMm / s.heightMm,
                                  height: 78,
                                  child: ZineObject(zine: z, previews: previews, photoId: lib.shelfPhotos[z.id]),
                                ),
                                const SizedBox(width: 20),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(z.name, style: zmTitle),
                                    Text(zineSummary(z), style: zmSub),
                                  ]),
                                ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          Container(
            color: Zm.matDeep,
            padding: EdgeInsets.fromLTRB(6, 10, 12, 10 + MediaQuery.paddingOf(context).bottom),
            child: Row(children: [
              ZmIconButton(icon: 'back', label: 'Close search', onPressed: () => Navigator.pop(context)),
              Expanded(
                child: TextField(
                  key: const Key('search'),
                  controller: _text,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (found.length == 1) open(found.single);
                  },
                  style: zmField,
                  decoration: zmFieldDecoration(hint: 'Search by name'),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
