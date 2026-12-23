// All pages in a grid, to change their order. Works on the open editor, so
// a move is one undo step there.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_providers.dart';
import '../../core/page_grid.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import '../view_models/editor_controller.dart';

class PagesScreen extends ConsumerWidget {
  const PagesScreen({super.key, required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: ZmBackground(
          child: SafeArea(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => Column(children: [
                ZmHeader(title: 'Pages', actions: [
                  ZmIconButton(icon: 'undo', label: 'Undo', onPressed: controller.canUndo ? controller.undo : null),
                ]),
                Expanded(
                  child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 14), children: [
                    PageGrid(zine: controller.zine, previews: ref.read(appServicesProvider).previews, onMove: controller.movePageTo),
                    const SizedBox(height: 12),
                    Text('Hold a page and drag it to change the order. The covers stay put.', textAlign: TextAlign.center, style: zmNote),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                  child: ZmButton(label: 'Done', wide: true, onPressed: () => Navigator.pop(context)),
                ),
              ]),
            ),
          ),
        ),
      );
}
