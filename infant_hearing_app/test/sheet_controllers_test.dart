import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:infant_hearing_app/shared/widgets/sheet_controllers.dart';

/// The care and profile sheets create their text controllers before
/// `showModalBottomSheet` and used to dispose them right after the `await`,
/// while the sheet was still sliding out. The keyboard closing during that
/// animation rebuilt the text field and threw "A TextEditingController was
/// used after being disposed". SheetControllers disposes them only once the
/// sheet has left the screen.
void main() {
  bool isDisposed(ChangeNotifier c) {
    try {
      ChangeNotifier.debugAssertNotDisposed(c);
      return false;
    } on FlutterError {
      return true;
    }
  }

  Future<BuildContext> pumpHome(WidgetTester tester) async {
    late BuildContext home;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (c) {
          home = c;
          return const SizedBox.expand();
        }),
      ),
    ));
    return home;
  }

  /// Same shape as the app's sheets: padding for the keyboard, a text field
  /// with focus, and a button that pops with true.
  Future<bool?> openSheet(BuildContext home, TextEditingController notes) {
    return showModalBottomSheet<bool>(
      context: home,
      isScrollControlled: true,
      builder: (ctx) => SheetControllers(
        controllers: [notes],
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: notes, autofocus: true),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('saving: the text is readable after the await, no error while the keyboard closes, disposed afterwards',
      (tester) async {
    addTearDown(tester.view.resetViewInsets);
    final home = await pumpHome(tester);
    final notes = TextEditingController(text: 'family not at home');
    String? textAfterAwait;
    final done = openSheet(home, notes).then((saved) {
      if (saved == true) textAfterAwait = notes.text;
    });
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 300); // keyboard up
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await done;
    expect(textAfterAwait, 'family not at home');
    expect(isDisposed(notes), isFalse, reason: 'the sheet is still closing');

    tester.view.viewInsets = FakeViewPadding.zero; // keyboard closes during the slide-out
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Save'), findsNothing);
    expect(isDisposed(notes), isTrue);
  });

  testWidgets('closing without saving (tap outside) also disposes the controllers', (tester) async {
    final home = await pumpHome(tester);
    final notes = TextEditingController();
    final result = openSheet(home, notes);
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(20, 20)); // the dimmed area above the sheet
    await tester.pumpAndSettle();

    expect(await result, isNull);
    expect(tester.takeException(), isNull);
    expect(isDisposed(notes), isTrue);
  });

  testWidgets('rebuilding the sheet keeps the same controllers alive', (tester) async {
    addTearDown(tester.view.resetViewInsets);
    final home = await pumpHome(tester);
    final notes = TextEditingController(text: 'x');
    final result = openSheet(home, notes);
    await tester.pumpAndSettle();

    // Keyboard opening and closing rebuilds the sheet's builder.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    expect(isDisposed(notes), isFalse);
    notes.text = 'still usable';
    await tester.pump();
    expect(find.text('still usable'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(await result, isTrue);
    expect(isDisposed(notes), isTrue);
  });
}
