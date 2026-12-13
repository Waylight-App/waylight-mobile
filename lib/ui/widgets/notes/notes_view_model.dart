import 'package:flutter/foundation.dart';

import 'package:waylight_mobile/data/repositories/notes/notes_repository.dart';
import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/domain/models/note.dart';
import 'package:waylight_mobile/utils/command.dart';
import 'package:waylight_mobile/utils/deferred_actions.dart';
import 'package:waylight_mobile/utils/result.dart';

/// Which notes a notes widget shows, as the web interface stores it.
enum NotesScope {
  /// Only pinned notes; the default.
  pinned,

  /// All notes, pinned first.
  all;

  /// Reads the widget configuration.
  static NotesScope fromJson(Map<String, Object?> json) =>
      json['scope'] == 'all' ? all : pinned;
}

/// The state of a notes widget (#65).
class NotesViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading.
  NotesViewModel({
    required this.scope,
    required this._serverRepository,
    required this._notesRepository,
    Duration undoWindow = DeferredActions.defaultWindow,
  }) {
    _deferred = DeferredActions(window: undoWindow, onChange: notifyListeners);
    load = Command0(_load)..execute().ignore();
    _loadRole().ignore();
  }

  /// Which notes are shown.
  final NotesScope scope;
  final ServerRepository _serverRepository;
  final NotesRepository _notesRepository;
  late final DeferredActions _deferred;
  final _gone = <String>{};
  Exception? _lastError;
  bool _disposed = false;
  bool _canEdit = false;

  /// Whether the account may create notes; guests and kiosks may not.
  bool get canEdit => _canEdit;

  Future<void> _loadRole() async {
    if (await _serverRepository.status() case Ok(:final value)) {
      _canEdit = value.role != 'guest' && value.role != 'kiosk';
      notifyListeners();
    }
  }

  /// Loads the notes; run again to reload.
  late final Command0<List<Note>> load;

  /// [notes] without the ones removed, also while their removal can still
  /// be undone (#352).
  List<Note> visible(List<Note> notes) => [
    for (final n in notes)
      if (!_gone.contains(n.id) && !_deferred.isPending(n.id)) n,
  ];

  /// Removes [note] after a few seconds, which leave time to undo it.
  void remove(Note note) => _deferred.defer(
    note.id,
    action: QuickAction.removed,
    name: note.title,
    commit: () => _remove(note),
  );

  Future<void> _remove(Note note) async {
    final server = _serverRepository.current;
    if (server == null) return;
    _gone.add(note.id);
    if (await _notesRepository.delete(server, note.id) case Error(
      :final error,
    )) {
      _gone.remove(note.id);
      _lastError = error;
      notifyListeners();
      await load.execute();
    }
  }

  /// The offer to undo the last removal, once.
  UndoOffer? takeUndoOffer() => _deferred.takeOffer();

  /// The last refused removal, once; the view shows it as a message.
  Exception? takeLastError() {
    final error = _lastError;
    _lastError = null;
    return error;
  }

  /// Sends the removals that still wait for their undo.
  Future<void> flushQuickActions() => _deferred.flush();

  Future<Result<List<Note>>> _load() async {
    final server = _serverRepository.current;
    if (server == null) return const Result.error(NotConnectedException());
    return _notesRepository.notes(
      server,
      pinnedOnly: scope == NotesScope.pinned,
    );
  }

  // Removals still waiting are sent when the view goes away; their late
  // answers must not notify a disposed view model.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _deferred.flush().ignore();
    _disposed = true;
    load.dispose();
    super.dispose();
  }
}
