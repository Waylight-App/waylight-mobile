import 'package:flutter/foundation.dart';

import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/data/repositories/shopping/shopping_repository.dart';
import 'package:waylight_mobile/domain/models/api_exception.dart';
import 'package:waylight_mobile/domain/models/shopping.dart';
import 'package:waylight_mobile/utils/command.dart';
import 'package:waylight_mobile/utils/deferred_actions.dart';
import 'package:waylight_mobile/utils/result.dart';

/// The state of the shopping list widget (#145).
///
/// Changes show at once and are undone when the server refuses them; the
/// failure is kept for a message, see [takeLastError].
class ShoppingViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading.
  ShoppingViewModel({
    required this._serverRepository,
    required this._shoppingRepository,
    Duration undoWindow = DeferredActions.defaultWindow,
  }) {
    _deferred = DeferredActions(window: undoWindow, onChange: notifyListeners);
    load = Command0(_load)..execute().ignore();
  }

  final ServerRepository _serverRepository;
  final ShoppingRepository _shoppingRepository;
  late final DeferredActions _deferred;
  bool _disposed = false;

  ShoppingList? _list;
  List<ShoppingList> _lists = const [];
  List<ShoppingGroup> _groups = const [];
  List<ShoppingItem> _items = const [];
  Exception? _lastError;

  /// Loads the current list and its items; run again to reload.
  late final Command0<void> load;

  /// The list shown, or `null` when the account has none yet.
  ShoppingList? get list => _list;

  /// All lists the account can see.
  List<ShoppingList> get lists => _lists;

  /// With whom the list shown is shared; `null` when it is private.
  ShoppingShare? get sharedWith => _list?.sharedWith(_groups);

  /// Shows [list] instead; the choice lasts while the view model lives.
  Future<void> select(ShoppingList list) async {
    _list = list;
    _items = const [];
    notifyListeners();
    await load.execute();
  }

  /// Open items first, then the ones in the basket; an item ticked off
  /// that can still be undone (#352) is in the basket already.
  List<ShoppingItem> get items {
    final shown = [
      for (final i in _items) _deferred.isPending(i.id) ? i.withDone(true) : i,
    ];
    return [...shown.where((i) => !i.done), ...shown.where((i) => i.done)];
  }

  /// Sends the quick actions that still wait for their undo.
  Future<void> flushQuickActions() => _deferred.flush();

  /// The offer to undo the last quick action, once.
  UndoOffer? takeUndoOffer() => _deferred.takeOffer();

  /// The last refused change, once; the view shows it as a message.
  Exception? takeLastError() {
    final e = _lastError;
    _lastError = null;
    return e;
  }

  Future<Result<void>> _load() async {
    final server = _serverRepository.current;
    if (server == null) return const Result.error(NotConnectedException());
    final overview = await _shoppingRepository.overview(server);
    switch (overview) {
      case Error(:final error):
        return Result.error(error);
      case Ok(:final value):
        final lists = value.lists;
        _lists = lists;
        final chosen = _list?.id ?? value.current;
        _list = lists.isEmpty
            ? null
            : lists.firstWhere(
                (l) => l.id == chosen,
                orElse: () => lists.first,
              );
    }
    // Names are a nicety: without them a group reads as an unnamed group.
    _groups = switch (await _shoppingRepository.groups(server)) {
      Ok(:final value) => value,
      Error() => const [],
    };
    final list = _list;
    if (list == null) {
      _items = const [];
      notifyListeners();
      return const Result.ok(null);
    }
    final items = await _shoppingRepository.items(server, list.id);
    switch (items) {
      case Ok(:final value):
        _items = value;
        notifyListeners();
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  /// Ticks [item] off or on again. Ticking off waits a few seconds so that
  /// it can be undone; ticking it again meanwhile undoes it.
  Future<void> toggle(ShoppingItem item) async {
    if (_deferred.undo(item.id)) return;
    // Another list may be shown by the time the tick is sent.
    final list = _list;
    if (list == null) return;
    if (item.done) return _send(list, item);
    _deferred.defer(
      item.id,
      action: QuickAction.tickedOff,
      name: item.summary,
      commit: () => _send(list, item),
    );
  }

  Future<void> _send(ShoppingList list, ShoppingItem item) async {
    final server = _serverRepository.current;
    if (server == null) return;
    _replace(item.withDone(!item.done));
    final result = await _shoppingRepository.setDone(
      server,
      list.id,
      item.id,
      done: !item.done,
    );
    if (result case Error(:final error)) {
      _replace(item);
      _fail(error);
    }
  }

  /// Adds [summary] to the list; empty text is ignored.
  Future<void> add(String summary) async {
    final text = summary.trim();
    final (server, list) = (_serverRepository.current, _list);
    if (text.isEmpty || server == null || list == null) return;
    switch (await _shoppingRepository.add(server, list.id, text)) {
      case Ok(:final value):
        _items = [..._items, value];
        notifyListeners();
      case Error(:final error):
        _fail(error);
    }
  }

  /// Removes the items in the basket.
  Future<void> clearCompleted() async {
    await _deferred.flush();
    final (server, list) = (_serverRepository.current, _list);
    if (server == null || list == null) return;
    final before = _items;
    _items = _items.where((i) => !i.done).toList();
    notifyListeners();
    if (await _shoppingRepository.clearCompleted(server, list.id) case Error(
      :final error,
    )) {
      _items = before;
      _fail(error);
    }
  }

  void _replace(ShoppingItem item) {
    _items = [for (final i in _items) i.id == item.id ? item : i];
    notifyListeners();
  }

  void _fail(Exception error) {
    _lastError = error;
    notifyListeners();
  }

  // Quick actions still waiting are sent when the view goes away; their
  // late answers must not notify a disposed view model.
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

/// Whether [error] means the module has no list configured.
bool isNotConfigured(Exception error) =>
    error is ApiException && error.failure == ApiFailure.notFound;
