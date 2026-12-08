import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:waylight_mobile/ui/widgets/common/undo_snack_listener.dart';
import 'package:waylight_mobile/utils/deferred_actions.dart';

import '../../../testing/pump_app.dart';

void main() {
  late DeferredActions actions;
  late ChangeNotifier changes;
  late List<String> sent;

  setUp(() {
    changes = ChangeNotifier();
    sent = [];
    actions = DeferredActions(onChange: () => changes.notifyListeners());
  });

  Widget listener({required bool shown}) => Scaffold(
    body: shown
        ? UndoSnackListener(
            listenable: changes,
            takeOffer: actions.takeOffer,
            flush: actions.flush,
            child: const SizedBox.shrink(),
          )
        : const SizedBox.shrink(),
  );

  void tick() => actions.defer(
    'a',
    action: QuickAction.tickedOff,
    name: 'Bread',
    commit: () async => sent.add('a'),
  );

  testWidgets('the snack bar goes away with its widget', (tester) async {
    await tester.pumpScreen(listener(shown: true));
    tick();
    await tester.pumpAndSettle();
    expect(find.text(l10nEn.quickUndo), findsOneWidget);

    await tester.pumpScreen(listener(shown: false));
    await tester.pumpAndSettle();

    expect(find.text(l10nEn.quickUndo), findsNothing);
    await actions.flush();
  });

  testWidgets('a message waiting behind the offer stays', (tester) async {
    await tester.pumpScreen(listener(shown: true));
    tick();
    await tester.pumpAndSettle();
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last))
        .showSnackBar(const SnackBar(content: Text('Refused')));

    await tester.pumpScreen(listener(shown: false));
    await tester.pumpAndSettle();

    expect(find.text('Refused'), findsOneWidget);
    await actions.flush();
  });

  testWidgets('pausing the app sends what waits', (tester) async {
    await tester.pumpScreen(listener(shown: true));
    tick();
    await tester.pumpAndSettle();

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(sent, ['a']);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(find.text(l10nEn.quickUndo), findsNothing);
  });
}
