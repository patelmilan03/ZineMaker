// Folding without touching the phone: "next" and "back" by voice, the volume
// buttons, and a screen that stays on. Implemented in HandsFree.kt on channel
// `zinemaker/hands`. Speech is recognised on the phone itself, or not at all.

import 'dart:async';

import 'package:flutter/services.dart';

enum VoiceStart {
  listening,

  /// The person said no to the microphone.
  denied,

  /// Android no longer asks; only its settings can allow the microphone.
  blocked,

  /// This phone can't recognise English speech by itself.
  unavailable,

  /// The phone is fetching its English voice pack.
  downloading,

  /// Stopped before it began.
  stopped,
}

sealed class HandsEvent {
  const HandsEvent();
}

/// Words so far in one stretch of speech; [done] is its last event.
class Heard extends HandsEvent {
  const Heard(this.text, {this.done = false});
  final String text;
  final bool done;
}

class VolumePressed extends HandsEvent {
  const VolumePressed({required this.up});
  final bool up;
}

/// The phone gave up listening.
class VoiceStopped extends HandsEvent {
  const VoiceStopped();
}

abstract interface class HandsFree {
  Stream<HandsEvent> get events;

  /// Whether speech can be recognised on this phone, without the internet.
  Future<bool> voiceAvailable();

  /// Asks for the microphone when needed, then listens until [stopListening].
  Future<VoiceStart> listen();
  Future<void> stopListening();

  /// While on, the volume buttons come here and leave the volume alone.
  Future<void> volumeKeys(bool on);
  Future<void> keepAwake(bool on);

  /// Android's settings for this app, to allow the microphone.
  Future<void> openSettings();
}

class AndroidHandsFree implements HandsFree {
  AndroidHandsFree();

  static const _channel = MethodChannel('zinemaker/hands');

  late final StreamController<HandsEvent> _events = () {
    _channel.setMethodCallHandler((call) async {
      final event = switch (call.method) {
        'heard' => Heard((call.arguments as Map)['text'] as String, done: (call.arguments as Map)['done'] as bool),
        'volume' => VolumePressed(up: call.arguments as bool),
        'stopped' => const VoiceStopped(),
        _ => null,
      };
      if (event != null) _events.add(event);
    });
    return StreamController<HandsEvent>.broadcast();
  }();

  @override
  Stream<HandsEvent> get events => _events.stream;

  @override
  Future<bool> voiceAvailable() async => await _channel.invokeMethod<bool>('voiceAvailable') ?? false;

  @override
  Future<VoiceStart> listen() async {
    try {
      return VoiceStart.values.byName((await _channel.invokeMethod<String>('listen'))!);
    } on PlatformException {
      return VoiceStart.unavailable;
    }
  }

  @override
  Future<void> stopListening() => _channel.invokeMethod<void>('stopListening');

  @override
  Future<void> volumeKeys(bool on) => _channel.invokeMethod<void>('volumeKeys', on);

  @override
  Future<void> keepAwake(bool on) => _channel.invokeMethod<void>('keepAwake', on);

  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');
}

/// Finds the commands in speech that is still being recognised. The same words
/// arrive again and again while a sentence grows, so each is counted once.
class SpokenCommands {
  int _next = 0, _back = 0;

  static final _word = RegExp('[a-z]+');

  /// The steps to take, 1 for "next" and -1 for "back", for what is new.
  List<int> hear(Heard heard) {
    final words = _word.allMatches(heard.text.toLowerCase()).map((m) => m[0]);
    final steps = <int>[];
    var next = 0, back = 0;
    for (final w in words) {
      if (w == 'next' && ++next > _next) steps.add(1);
      if (w == 'back' && ++back > _back) steps.add(-1);
    }
    // A later guess may drop a word already acted on; it stays counted.
    if (next > _next) _next = next;
    if (back > _back) _back = back;
    if (heard.done) _next = _back = 0;
    return steps;
  }
}
