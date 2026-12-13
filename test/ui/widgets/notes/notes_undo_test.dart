import 'package:flutter_test/flutter_test.dart';
import 'package:waylight_mobile/domain/models/api_exception.dart';
import 'package:waylight_mobile/domain/models/note.dart';
import 'package:waylight_mobile/domain/models/server_status.dart';
import 'package:waylight_mobile/ui/widgets/notes/notes_view_model.dart';
import 'package:waylight_mobile/utils/deferred_actions.dart';
import 'package:waylight_mobile/utils/result.dart';

import '../../../testing/fakes/fake_notes_repository.dart';
import '../../../testing/fakes/fake_server_repository.dart';

void main() {
  const router = Note(id: 'n1', title: 'Router', body: '');
  const recipe = Note(id: 'n2', title: 'Recipe', body: '');
  late FakeNotesRepository notes;
  late NotesViewModel vm;

  setUp(() async {
    notes = FakeNotesRepository()..result = const Result.ok([router, recipe]);
    vm = NotesViewModel(
      scope: NotesScope.all,
      serverRepository: FakeServerRepository(current: testServer()),
      notesRepository: notes,
    );
    while (vm.load.result == null) {
      await Future<void>.delayed(Duration.zero);
    }
  });

  List<String> shown() => vm
      .visible((vm.load.result! as Ok<List<Note>>).value)
      .map((n) => n.id)
      .toList();

  for (final (role, allowed) in [
    ('owner', true),
    ('member', true),
    ('guest', false),
    ('kiosk', false),
  ]) {
    test(
      'the $role role ${allowed ? 'may' : 'may not'} create notes',
      () async {
        final server = FakeServerRepository(current: testServer())
          ..statusResult = Result.ok(
            ServerStatus(setupRequired: false, role: role),
          );
        final roleVm = NotesViewModel(
          scope: NotesScope.all,
          serverRepository: server,
          notesRepository: notes,
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(roleVm.canEdit, allowed);
        roleVm.dispose();
      },
    );
  }

  test('a removed note is hidden and sent after the undo time', () async {
    vm.remove(router);
    final offer = vm.takeUndoOffer()!;
    expect(offer.action, QuickAction.removed);
    expect(offer.name, 'Router');
    expect(shown(), ['n2']);
    expect(notes.changes, isEmpty);

    await vm.flushQuickActions();

    expect(shown(), ['n2']);
    expect(notes.changes, ['delete:n1']);
  });

  test('undo brings the note back and sends nothing', () async {
    vm.remove(router);
    vm.takeUndoOffer()!.undo();
    await vm.flushQuickActions();

    expect(shown(), ['n1', 'n2']);
    expect(notes.changes, isEmpty);
  });

  test('a refusal after the view is gone reloads nothing', () async {
    notes.fail = const ApiException(ApiFailure.conflict);
    vm
      ..remove(router)
      ..dispose();
    await Future<void>.delayed(Duration.zero);

    expect(notes.changes, ['delete:n1']);
    expect(notes.calls, hasLength(1));
  });

  test('a refused removal brings the note back with a message', () async {
    notes.fail = const ApiException(ApiFailure.unreachable);
    vm.remove(router);
    await vm.flushQuickActions();

    expect(shown(), ['n1', 'n2']);
    expect(vm.takeLastError(), isA<ApiException>());
  });
}
