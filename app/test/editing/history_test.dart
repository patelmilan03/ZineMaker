import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/editing/history.dart';

void main() {
  group('EditHistory (B5 / D16b)', () {
    test('starts empty', () {
      final h = EditHistory<int>(0);
      expect(h.value, 0);
      expect(h.canUndo, isFalse);
      expect(h.canRedo, isFalse);
    });

    test('each commit is one undo step', () {
      final h = EditHistory<int>(0)
        ..commit(1)
        ..commit(2);
      expect(h.undo(), 1);
      expect(h.undo(), 0);
      expect(h.canUndo, isFalse);
      expect(h.redo(), 1);
      expect(h.redo(), 2);
      expect(h.canRedo, isFalse);
    });

    test('a new commit after undo drops the redo branch', () {
      final h = EditHistory<int>(0)
        ..commit(1)
        ..commit(2)
        ..undo()
        ..commit(5);
      expect(h.canRedo, isFalse);
      expect(h.undo(), 1);
    });

    test('committing the same value adds no step', () {
      final h = EditHistory<int>(0)..commit(0);
      expect(h.canUndo, isFalse);
    });

    test('typing in one field coalesces until a pause', () {
      var now = DateTime(2026);
      final h = EditHistory<String>('', clock: () => now);
      h.commit('a', coalesceKey: 'p2.caption');
      now = now.add(const Duration(milliseconds: 400));
      h.commit('ab', coalesceKey: 'p2.caption');
      now = now.add(const Duration(milliseconds: 900));
      h.commit('abc', coalesceKey: 'p2.caption');
      expect(h.undo(), '');
      // a pause of 1 s or more starts a new step
      h.redo();
      now = now.add(const Duration(milliseconds: 1000));
      h.commit('abcd', coalesceKey: 'p2.caption');
      expect(h.undo(), 'abc');
    });

    test('a different field or a plain commit breaks the run', () {
      var now = DateTime(2026);
      final h = EditHistory<String>('', clock: () => now);
      h.commit('a', coalesceKey: 'p2.caption');
      h.commit('ab', coalesceKey: 'p3.body');
      expect(h.undo(), 'a');
      h.redo();
      h.commit('abX');
      h.commit('abXY', coalesceKey: 'p3.body');
      expect(h.undo(), 'abX');
    });

    test('breakCoalescing ends a typing run (page change)', () {
      final h = EditHistory<String>('');
      h.commit('a', coalesceKey: 'k');
      h.breakCoalescing();
      h.commit('ab', coalesceKey: 'k');
      expect(h.undo(), 'a');
    });

    test('undo ends a typing run, so the next keystroke is a new step', () {
      final h = EditHistory<String>('');
      h.commit('a', coalesceKey: 'k');
      h.commit('ab', coalesceKey: 'k');
      h.undo();
      h.commit('x', coalesceKey: 'k');
      expect(h.undo(), '');
      expect(h.canUndo, isFalse);
    });

    test('keeps at most 100 steps', () {
      final h = EditHistory<int>(0);
      for (var i = 1; i <= 150; i++) {
        h.commit(i);
      }
      var steps = 0;
      while (h.canUndo) {
        h.undo();
        steps++;
      }
      expect(steps, 100);
      expect(h.value, 50);
    });

    test('replace changes the present without a step (live drag)', () {
      final h = EditHistory<int>(0)..replace(5);
      expect(h.value, 5);
      expect(h.canRedo, isFalse);
      h.commit(6);
      expect(h.undo(), 0, reason: 'the drag-start value is what undo returns to');
    });
  });
}
