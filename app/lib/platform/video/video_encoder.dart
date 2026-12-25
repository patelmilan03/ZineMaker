// Frames to an MP4 file with the phone's own H.264 encoder. Implemented in
// FlipVideo.kt on channel `zinemaker/video`.

import 'package:flutter/services.dart';

abstract interface class VideoEncoder {
  /// Starts a film and keeps the screen on. False when this phone has no
  /// encoder for the size.
  Future<bool> start({required int width, required int height, required int fps});

  /// Adds one RGBA picture that stays for [repeat] frames. Finishes when it is
  /// encoded, so frames never pile up in memory.
  Future<void> frame(Uint8List rgba, {int repeat = 1});

  /// Ends the film and gives the MP4 file.
  Future<Uint8List> finish();

  /// Stops and throws the film away. Safe to call at any time.
  Future<void> cancel();
}

class AndroidVideoEncoder implements VideoEncoder {
  const AndroidVideoEncoder();

  static const _channel = MethodChannel('zinemaker/video');

  @override
  Future<bool> start({required int width, required int height, required int fps}) async =>
      await _channel.invokeMethod<bool>('start', {'width': width, 'height': height, 'fps': fps}) ?? false;

  @override
  Future<void> frame(Uint8List rgba, {int repeat = 1}) => _channel.invokeMethod<void>('frame', {'rgba': rgba, 'repeat': repeat});

  @override
  Future<Uint8List> finish() async => (await _channel.invokeMethod<Uint8List>('finish'))!;

  @override
  Future<void> cancel() => _channel.invokeMethod<void>('cancel');
}
