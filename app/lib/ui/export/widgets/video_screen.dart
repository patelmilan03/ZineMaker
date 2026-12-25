// Flip video: the zine's pages turning on the mat, shown live while a shape
// and a speed are picked, then saved to the gallery or shared as an MP4.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/pdf_saver.dart';
import '../../../data/services/posthog_setup.dart';
import '../../../domain/core/model.dart';
import '../../../domain/print/print_units.dart' show safeFilename;
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import '../../preview/widgets/page_images.dart';
import '../flip_video.dart';

class VideoScreen extends ConsumerStatefulWidget {
  const VideoScreen({super.key, required this.zineId});
  final String zineId;

  @override
  ConsumerState<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends ConsumerState<VideoScreen> {
  var _shape = VideoShape.story;
  var _speed = VideoSpeed.normal;
  bool _running = false;
  bool _cancelled = false;
  double _progress = 0;
  int _page = 1;
  // The last video made, reused until the zine or a choice changes.
  (Zine, VideoShape, VideoSpeed, Uint8List)? _made;

  @override
  void initState() {
    super.initState();
    final z = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (z != null) ref.read(appServicesProvider).previews.load(imageIdsOf(z));
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  Future<NamedFile?> _make(Zine zine) async {
    if (_running) return null;
    final name = '${safeFilename(zine.name)}-${_shape.name}.mp4';
    if (_made case (final z, final shape, final speed, final bytes) when identical(z, zine) && shape == _shape && speed == _speed) {
      return (name: name, bytes: bytes);
    }
    setState(() {
      _running = true;
      _cancelled = false;
      _progress = 0;
      _page = 1;
    });
    try {
      final services = ref.read(appServicesProvider);
      final bytes = await makeFlipVideo(
        zine,
        shape: _shape,
        speed: _speed,
        previews: services.previews,
        encoder: services.video,
        isCancelled: () => _cancelled,
        onProgress: (done, page) {
          if (mounted) {
            setState(() {
              _progress = done;
              _page = page;
            });
          }
        },
      );
      if (bytes == null) {
        if (mounted) toast(context, 'Stopped. No video was made.');
        return null;
      }
      _made = (zine, _shape, _speed, bytes);
      return (name: name, bytes: bytes);
    } catch (e) {
      debugPrint('[video] $e');
      if (mounted) toast(context, e is NoVideoEncoder ? 'This phone can’t make videos.' : 'The video could not be made.', error: true);
      return null;
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  void _exported(String method) => captureEvent('zine_video_exported', {'method': method, 'shape': _shape.name, 'speed': _speed.name});

  Future<void> _share(Zine zine) async {
    final file = await _make(zine);
    if (file == null || !mounted) return;
    final r = await ref.read(appServicesProvider).saver.share([file]);
    if (r.ok) _exported('share');
    if (r.outcome == SaveOutcome.failed && mounted) toast(context, r.message!, error: true);
  }

  Future<void> _save(Zine zine) async {
    final file = await _make(zine);
    if (file == null || !mounted) return;
    final saver = ref.read(appServicesProvider).saver;
    var r = await saver.saveToGallery([file]);
    var where = 'in your gallery';
    if (!r.ok) {
      // Before Android 10 the gallery needs a permission; "Save to" does not.
      r = await saver.save(file.bytes, file.name);
      where = 'saved';
    }
    if (r.ok) _exported('save');
    if (!mounted) return;
    if (r.ok) toast(context, 'The video is $where.');
    if (r.outcome == SaveOutcome.failed) toast(context, r.message ?? 'Couldn’t save the video.', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final zine = ref.watch(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    final timeline = FlipTimeline(zine.pageCount ~/ 2, _speed);
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _cancelled = true);
      },
      child: Scaffold(
        body: ZmBackground(
          child: Column(children: [
            const SafeArea(bottom: false, child: ZmHeader(title: 'Flip video')),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _shape.size.aspectRatio,
                    child: DecoratedBox(
                      decoration: BoxDecoration(boxShadow: Zm.paperShadow),
                      child: _running
                          ? ColoredBox(color: Zm.matDeep)
                          : _FlipPreview(key: ValueKey((_shape, _speed)), zine: zine, shape: _shape, timeline: timeline),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              decoration: Zm.panelBox(raised: true),
              padding: EdgeInsets.fromLTRB(18, 16, 18, 12 + MediaQuery.paddingOf(context).bottom),
              child: _running ? _busy(zine) : _choices(zine, timeline),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _choices(Zine zine, FlipTimeline timeline) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Shape', style: zmLabel),
        const SizedBox(height: 6),
        Segmented<VideoShape>(
          label: 'Shape',
          options: [for (final s in VideoShape.values) SegOption(s, s.label)],
          value: _shape,
          onChanged: (s) => setState(() => _shape = s),
        ),
        const SizedBox(height: 12),
        Text('Speed', style: zmLabel),
        const SizedBox(height: 6),
        Segmented<VideoSpeed>(
          label: 'Speed',
          options: [for (final s in VideoSpeed.values) SegOption(s, s.label)],
          value: _speed,
          onChanged: (s) => setState(() => _speed = s),
        ),
        const SizedBox(height: 10),
        Text('${timeline.seconds.round()} seconds, no sound', style: zmNoteInk),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: ZmButton(key: const Key('video-share'), label: 'Share', kind: ZmButtonKind.secondary, wide: true, onPressed: () => _share(zine))),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: ZmButton(key: const Key('video-save'), label: 'Save the video', wide: true, onPressed: () => _save(zine))),
        ]),
      ]);

  Widget _busy(Zine zine) => Semantics(
        liveRegion: true,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Turning the pages', style: zmH1),
          const SizedBox(height: 6),
          Text(_cancelled ? 'Stopping' : 'Page $_page of ${zine.pageCount}. Keep this screen open.', style: zmBody),
          const SizedBox(height: 14),
          LinearProgressIndicator(value: _progress, minHeight: 14, color: Zm.solid, backgroundColor: Zm.subtle),
          const SizedBox(height: 14),
          ZmButton(label: 'Cancel', kind: ZmButtonKind.secondary, wide: true, onPressed: _cancelled ? null : () => setState(() => _cancelled = true)),
        ]),
      );
}

/// The video before it is made, over and over. With animations turned off it
/// stands still on the first open pages.
class _FlipPreview extends ConsumerStatefulWidget {
  const _FlipPreview({super.key, required this.zine, required this.shape, required this.timeline});

  final Zine zine;
  final VideoShape shape;
  final FlipTimeline timeline;

  @override
  ConsumerState<_FlipPreview> createState() => _FlipPreviewState();
}

class _FlipPreviewState extends ConsumerState<_FlipPreview> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: Duration(milliseconds: (widget.timeline.seconds * 1000).round()));
  late final Animation<double> _turned = _clock.drive(Animatable.fromCallback((v) => widget.timeline.turnedAt(v * widget.timeline.seconds)));
  late final _images = PageImages(ref.read(appServicesProvider).previews);
  double _pictureWidth = 1;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _clock.addListener(_keepPictures);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _still ? _clock.stop() : _clock.repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    _images.dispose();
    super.dispose();
  }

  void _keepPictures() => _images.show(widget.zine, _still ? 1 : _turned.value.floor(), _pictureWidth);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        _pictureWidth = FlipFramePainter.pageWidth(widget.zine, widget.shape) *
            (box.maxWidth / widget.shape.size.width) *
            MediaQuery.devicePixelRatioOf(context);
        _keepPictures();
        return Semantics(
          label: 'Preview of the video: the pages of ${widget.zine.name} turning.',
          child: RepaintBoundary(
            child: CustomPaint(
              size: box.biggest,
              painter: FlipFramePainter(
                zine: widget.zine,
                shape: widget.shape,
                turned: _still ? const AlwaysStoppedAnimation(1) : _turned,
                images: _images,
              ),
            ),
          ),
        );
      });
}
