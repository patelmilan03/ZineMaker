// Small pictures of a photo in every look, to pick one from.

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/looks.dart';
import '../../../platform/images/look_image.dart';
import '../../../platform/render/render.dart' show ImageSource, hexColor;
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';

const _thumb = Size(66, 84);

/// The looks of photo [imageId]; [value]'s inks are used in the Riso one.
class LookPicker extends ConsumerStatefulWidget {
  const LookPicker({super.key, required this.imageId, required this.value, required this.onChanged});

  final String? imageId;
  final LookSettings value;
  final ValueChanged<LookSettings> onChanged;

  @override
  ConsumerState<LookPicker> createState() => _LookPickerState();
}

class _LookPickerState extends ConsumerState<LookPicker> {
  final Map<String, ui.Image> _made = {};
  final Set<String> _making = {};
  ui.Image? _plain;
  String? _of;

  late final _previews = ref.read(appServicesProvider).previews..addListener(_update);

  @override
  void initState() {
    super.initState();
    _previews;
    _update();
  }

  @override
  void didUpdateWidget(LookPicker old) {
    super.didUpdateWidget(old);
    _update();
  }

  @override
  void dispose() {
    _previews.removeListener(_update);
    _forget();
    super.dispose();
  }

  void _forget() {
    _plain?.dispose();
    _plain = null;
    for (final img in _made.values) {
      img.dispose();
    }
    _made.clear();
  }

  LookSettings _with(PhotoLook? look) => LookSettings(look: look, inks: widget.value.inks);

  Future<void> _update() async {
    final id = widget.imageId;
    if (id != _of) {
      _forget();
      _of = id;
    }
    if (id == null) return;
    if (_plain == null) {
      final src = _previews.peek(id);
      if (src == null || !_making.add('')) return;
      final img = await _cut(src);
      _making.remove('');
      if (!mounted || _of != id) {
        img.dispose();
        return mounted ? _update() : null;
      }
      setState(() => _plain = img);
    }
    for (final look in PhotoLook.values) {
      final settings = _with(look);
      final key = settings.key;
      if (_made.containsKey(key) || !_making.add(key)) continue;
      unawaited(lookImage(_plain!, settings, enlarge: false).then((img) {
        _making.remove(key);
        if (!mounted || _of != id) return img.dispose();
        setState(() => _made[key] = img);
      }, onError: (Object e) {
        _making.remove(key);
        debugPrint('[looks] $e');
      }));
    }
  }

  /// The middle of the photo at the size it is shown.
  Future<ui.Image> _cut(ImageSource src) {
    final to = Offset.zero & (_thumb * 2.5);
    final from = Size(src.img.width.toDouble(), src.img.height.toDouble());
    final part = applyBoxFit(BoxFit.cover, from, to.size).source;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(src.img, Alignment.center.inscribe(part, Offset.zero & from), to, Paint()..filterQuality = FilterQuality.medium);
    final picture = recorder.endRecording();
    return picture.toImage(to.width.round(), to.height.round()).whenComplete(picture.dispose);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final look in <PhotoLook?>[null, ...PhotoLook.values])
            Padding(padding: const EdgeInsets.only(right: 8), child: _choice(look)),
        ]),
      );

  Widget _choice(PhotoLook? look) {
    final on = widget.value.look == look;
    final label = look?.label ?? 'Original';
    void pick() => widget.onChanged(widget.value.withLook(look));
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: on,
      label: label,
      excludeSemantics: true,
      onTap: pick,
      child: GestureDetector(
        key: Key('look-${look?.key ?? 'none'}'),
        behavior: HitTestBehavior.opaque,
        onTap: pick,
        child: SizedBox(
          width: _thumb.width + 12,
          child: Column(children: [
            Container(
              width: _thumb.width + 12,
              height: _thumb.height + 12,
              padding: EdgeInsets.all(on ? 3 : 4),
              decoration: optionBox(on),
              child: RawImage(image: look == null ? _plain : _made[_with(look).key] ?? _plain, fit: BoxFit.cover),
            ),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: zmLabel.copyWith(fontSize: 14, height: 1.15)),
          ]),
        ),
      ),
    );
  }
}

/// The ink pairs Riso can print with.
class InkPicker extends StatelessWidget {
  const InkPicker({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, pair) in inkPairs.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              inMutuallyExclusiveGroup: true,
              checked: i == value,
              label: pair.name,
              excludeSemantics: true,
              onTap: () => onChanged(i),
              child: GestureDetector(
                key: Key('inks-$i'),
                onTap: () => onChanged(i),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.all(7),
                  decoration: optionBox(i == value),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: ColoredBox(color: hexColor(pair.light))),
                    Expanded(child: ColoredBox(color: hexColor(pair.dark))),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ]);
}
