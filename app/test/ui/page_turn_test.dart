import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/ui/core/page_turn.dart';

void main() {
  Widget host(ValueNotifier<int> i, {bool blockOnPage = false}) => MaterialApp(
        home: ValueListenableBuilder<int>(
          valueListenable: i,
          builder: (context, v, _) => PageTurn(
            index: v,
            count: 3,
            onChanged: (n) => i.value = n,
            builder: (context, n) => Builder(
              builder: (context) => Listener(
                onPointerDown: (_) {
                  if (blockOnPage) PageTurn.blockSwipe(context);
                },
                child: SizedBox.expand(child: Center(child: Text('page $n'))),
              ),
            ),
          ),
        ),
      );

  testWidgets('swipe left goes forward, swipe right goes back, with a turn animation', (tester) async {
    final i = ValueNotifier(0);
    await tester.pumpWidget(host(i));
    await tester.dragFrom(const Offset(400, 300), const Offset(-200, 0));
    await tester.pump();
    expect(i.value, 1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('page 0'), findsWidgets); // old page still folding away (both halves)
    await tester.pumpAndSettle();
    expect(find.text('page 0'), findsNothing);
    expect(find.text('page 1'), findsOneWidget);
    await tester.dragFrom(const Offset(200, 300), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(i.value, 0);
  });

  testWidgets('no turn past the ends, on vertical drags, or when a child blocks the swipe', (tester) async {
    final i = ValueNotifier(0);
    await tester.pumpWidget(host(i));
    await tester.dragFrom(const Offset(200, 300), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(i.value, 0);
    await tester.dragFrom(const Offset(400, 100), const Offset(-60, 300));
    await tester.pumpAndSettle();
    expect(i.value, 0);
    await tester.pumpWidget(host(i, blockOnPage: true));
    await tester.dragFrom(const Offset(400, 300), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(i.value, 0);
  });
}
