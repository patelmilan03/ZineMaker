// Undo/redo for the editor (B5, recorded as D16b with the web app).
//
// One step per committed edit. Typing in one field coalesces into a single
// step until a pause of [coalesceWindow], a different field, a plain commit,
// an undo/redo or [breakCoalescing] (page change). Live changes during a drag
// use [replace]; the commit on release makes the step, and undo returns to
// the value before the drag. The editor keeps the
// history of the last few zines until the app closes (edit_memory.dart).

typedef Clock = DateTime Function();

class EditHistory<T> {
  EditHistory(T initial, {Clock? clock, this.maxSteps = 100, this.coalesceWindow = const Duration(seconds: 1)})
      : _present = initial,
        _stepStart = initial,
        _clock = clock ?? DateTime.now;

  final int maxSteps;
  final Duration coalesceWindow;
  final Clock _clock;

  final List<T> _past = [];
  final List<T> _future = [];
  T _present;
  // The last committed value: where undo goes back to after a live drag.
  T _stepStart;
  String? _runKey;
  DateTime? _runAt;

  T get value => _present;
  bool get canUndo => _past.isNotEmpty || !_same(_present, _stepStart);
  bool get canRedo => _future.isNotEmpty;

  /// Show [next] without making an undo step (a slider or photo drag).
  void replace(T next) => _present = next;

  /// Record [next] as an edit. Edits with the same [coalesceKey] close in
  /// time merge into one step.
  void commit(T next, {String? coalesceKey}) {
    final now = _clock();
    final merging = coalesceKey != null &&
        coalesceKey == _runKey &&
        _runAt != null &&
        now.difference(_runAt!) < coalesceWindow;
    if (_same(next, _stepStart) && !merging) {
      _present = next;
      return;
    }
    if (!merging) {
      _past.add(_stepStart);
      if (_past.length > maxSteps) _past.removeAt(0);
    }
    _future.clear();
    _present = next;
    _stepStart = next;
    _runKey = coalesceKey;
    _runAt = coalesceKey == null ? null : now;
  }

  /// Change the current value inside its own step: something worked out from
  /// the last edit a moment later, which undo takes away together with it.
  void amend(T Function(T) f) {
    final live = !_same(_present, _stepStart);
    final next = f(_present);
    _stepStart = live ? f(_stepStart) : next;
    _present = next;
  }

  void breakCoalescing() {
    _runKey = null;
    _runAt = null;
  }

  T undo() {
    breakCoalescing();
    if (!_same(_present, _stepStart)) {
      // An uncommitted live change: undo just drops it.
      _future.add(_present);
      _present = _stepStart;
      return _present;
    }
    if (_past.isEmpty) return _present;
    _future.add(_present);
    _present = _past.removeLast();
    _stepStart = _present;
    return _present;
  }

  T redo() {
    breakCoalescing();
    if (_future.isEmpty) return _present;
    _past.add(_stepStart);
    _present = _future.removeLast();
    _stepStart = _present;
    return _present;
  }

  static bool _same(Object? a, Object? b) => identical(a, b) || a == b;
}
