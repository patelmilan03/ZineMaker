// The end of the fold guide after printing: the zine is done. A photo of the
// real thing can take the place of its cover on the mat.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/model.dart';
import '../../../platform/images/photo_import.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import '../../editor/widgets/photo_picker.dart' show takePhotoBytes;
import '../../home/widgets/zine_object.dart';
import '../../welcome/widgets/welcome_screen.dart' show WowStamp;

class FoldedScreen extends ConsumerWidget {
  const FoldedScreen({super.key, required this.zineId});
  final String zineId;

  void _home(BuildContext context) => Navigator.of(context).popUntil((r) => r.isFirst);

  Future<void> _photo(BuildContext context, WidgetRef ref, Zine zine) async {
    try {
      final bytes = await takePhotoBytes();
      if (bytes == null) return;
      await ref.read(libraryProvider.notifier).setShelfPhoto(zine, bytes);
      if (!context.mounted) return;
      toast(context, 'That is its cover on your mat now.');
      _home(context);
    } on PhotoImportError catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    } catch (e) {
      debugPrint('[folded] $e');
      if (context.mounted) toast(context, 'The camera could not be opened.', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider).value;
    final zine = lib?.byId(zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    final s = zinePageSize(zine);
    return Scaffold(
      body: ZmBackground(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
              child: Row(children: [
                const Expanded(child: Align(alignment: Alignment.centerLeft, child: ZmLogo())),
                ZmIconButton(icon: 'close', label: 'Close', onPressed: () => _home(context)),
              ]),
            ),
            Expanded(
              child: Center(
                child: LayoutBuilder(builder: (context, box) {
                  final h = math.min(box.maxHeight * 0.8, 320.0);
                  return Transform.rotate(
                    angle: -0.07,
                    child: SizedBox(
                      width: h * s.widthMm / s.heightMm,
                      height: h,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Positioned.fill(child: ZineObject(zine: zine, previews: ref.read(appServicesProvider).previews, photoId: lib!.shelfPhotos[zineId])),
                        const Positioned(right: -30, top: -16, child: WowStamp()),
                      ]),
                    ),
                  );
                }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Column(children: [
                Text('That is a zine', textAlign: TextAlign.center, style: zmBig),
                const SizedBox(height: 6),
                Text('${zine.name}, folded. Leave it somewhere.', textAlign: TextAlign.center, style: zmNote.copyWith(fontSize: 18)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ZmButton(key: const Key('shelf-photo'), label: 'Take its photo for my mat', wide: true, onPressed: () => _photo(context, ref, zine)),
                const SizedBox(height: 10),
                ZmButton(
                  label: 'Print more copies',
                  kind: ZmButtonKind.onDesk,
                  wide: true,
                  onPressed: () => openExport(context, zine.id, replace: true),
                ),
                const SizedBox(height: 4),
                Center(child: LinkButton(label: 'Done', color: Zm.onMat, onPressed: () => _home(context))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
