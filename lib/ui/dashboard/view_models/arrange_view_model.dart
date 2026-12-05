import 'package:flutter/foundation.dart';

import 'package:waylight_mobile/data/repositories/dashboard/dashboard_repository.dart';
import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/domain/models/dashboard.dart';
import 'package:waylight_mobile/utils/command.dart';
import 'package:waylight_mobile/utils/result.dart';

/// A widget kind chosen in the gallery, in the size of the preview that
/// was tapped (#227).
typedef GalleryChoice = ({String kind, WidgetSize size});

/// The edit mode of one tab, right on the dashboard (#209): order, hidden
/// widgets and sizes (#208) of its phone layout, saved together; adding
/// widgets (#210); or a reset to the desktop grid.
class ArrangeViewModel extends ChangeNotifier {
  /// Creates the edit mode for [tab], as the dashboard shows it.
  ArrangeViewModel({
    required DashboardTab tab,
    required this._serverRepository,
    required this._dashboardRepository,
    this.setUpNeedOf,
  }) : tabId = tab.id,
       name = tab.name,
       _items = List.unmodifiable(tab.layout),
       _desktopRows = tab.desktopRows {
    save = Command0(_save);
    reset = Command0(_reset);
    kinds = Command0(_kinds);
    add = Command1(_add);
  }

  /// The tab being arranged.
  final String tabId;

  /// What a widget misses according to the server, so the previews show the
  /// same set-up card as the dashboard (#378).
  final String? Function(WidgetPlacement widget)? setUpNeedOf;

  /// The name of the tab.
  final String name;

  final ServerRepository _serverRepository;
  final DashboardRepository _dashboardRepository;

  List<PhoneLayoutItem> _items;
  int _desktopRows;
  bool _changed = false;

  /// The layout before [shorten], for [undoShorten]; `null` once anything
  /// else changed, so undo never throws away later edits.
  ({List<PhoneLayoutItem> items, bool changed})? _beforeShorten;

  /// Stores the layout.
  late final Command0<void> save;

  /// Lets the layout follow the desktop grid again.
  late final Command0<void> reset;

  /// Loads the widget kinds the server offers, for the gallery.
  late final Command0<List<String>> kinds;

  /// Adds a widget of the given kind to the tab, in the given size.
  late final Command1<void, GalleryChoice> add;

  /// The widgets in their phone order, hidden ones included.
  List<PhoneLayoutItem> get items => _items;

  /// Whether the layout differs from the one on the server.
  bool get changed => _changed;

  /// The widgets shown on phones, in their order.
  List<PhoneLayoutItem> get visible => [
    for (final item in _items)
      if (!item.hidden) item,
  ];

  /// The widgets hidden on phones.
  List<PhoneLayoutItem> get hidden => [
    for (final item in _items)
      if (item.hidden) item,
  ];

  int _indexOf(String id) => _items.indexWhere((i) => i.widget.id == id);

  void _update(List<PhoneLayoutItem> items) {
    _items = List.unmodifiable(items);
    _changed = true;
    _beforeShorten = null;
    notifyListeners();
  }

  /// Whether some widget has no size of its own and takes the full width
  /// (#336).
  bool get canShorten => _items.any((i) => i.size == null);

  /// Whether [undoShorten] can bring back the layout before [shorten].
  bool get canUndoShorten => _beforeShorten != null;

  /// Gives every widget without a size the default size of its kind from
  /// [defaultSize], so the tab gets shorter (#336). Sizes chosen before
  /// stay as they are. Returns how many widgets got a size.
  int shorten(WidgetSize Function(String kind) defaultSize) {
    if (!canShorten) return 0;
    final before = (items: _items, changed: _changed);
    final count = _items.where((i) => i.size == null).length;
    _update([
      for (final item in _items)
        item.size == null ? item.withSize(defaultSize(item.widget.kind)) : item,
    ]);
    _beforeShorten = before;
    return count;
  }

  /// Brings back the layout as it was before [shorten].
  void undoShorten() {
    final before = _beforeShorten;
    if (before == null) return;
    _items = before.items;
    _changed = before.changed;
    _beforeShorten = null;
    notifyListeners();
  }

  /// Moves widget [id] to the place of widget [targetId], as when it is
  /// dragged onto it: before it when moving up, after it when moving down.
  void moveOnto(String id, String targetId) {
    final from = _indexOf(id);
    final to = _indexOf(targetId);
    if (from < 0 || to < 0 || from == to) return;
    final list = [..._items];
    final item = list.removeAt(from);
    list.insert(to, item);
    _update(list);
  }

  /// Moves widget [id] one place earlier (`-1`) or later (`1`) among the
  /// visible widgets, for screen readers and keyboards.
  void moveBy(String id, int delta) {
    final shown = visible;
    final index = shown.indexWhere((i) => i.widget.id == id);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= shown.length) return;
    moveOnto(id, shown[target].widget.id);
  }

  /// Hides widget [id] on phones; it stays on the desktop.
  void hide(String id) => _setHidden(id, hidden: true);

  /// Shows widget [id] on phones again.
  void showAgain(String id) => _setHidden(id, hidden: false);

  void _setHidden(String id, {required bool hidden}) {
    final index = _indexOf(id);
    if (index < 0 || _items[index].hidden == hidden) return;
    final list = [..._items];
    list[index] = list[index].copyWith(hidden: hidden);
    _update(list);
  }

  /// Marks widget [id] as a favourite or takes the mark away (#333); the
  /// home tab shows favourites first.
  void toggleFavourite(String id) {
    final index = _indexOf(id);
    if (index < 0) return;
    final list = [..._items];
    list[index] = list[index].copyWith(favourite: !list[index].favourite);
    _update(list);
  }

  /// Sets the grid size of widget [id]; `null` shows it at the full width
  /// and its natural height (#208).
  void setSize(String id, WidgetSize? size) {
    final index = _indexOf(id);
    if (index < 0 || _items[index].size == size) return;
    final list = [..._items];
    list[index] = list[index].withSize(size);
    _update(list);
  }

  Future<Result<void>> _save() async {
    final server = _serverRepository.current;
    if (server == null) return const Result.error(NotConnectedException());
    final result = await _dashboardRepository.saveLayout(server, tabId, _items);
    if (result is Ok<void>) {
      _changed = false;
      _beforeShorten = null;
    }
    return result;
  }

  Future<Result<void>> _reset() async {
    final server = _serverRepository.current;
    if (server == null) return const Result.error(NotConnectedException());
    final result = await _dashboardRepository.resetLayout(server, tabId);
    if (result is Ok<void>) _changed = false;
    return result;
  }

  Future<Result<List<String>>> _kinds() async {
    final server = _serverRepository.current;
    if (server == null) return const Result.error(NotConnectedException());
    final result = await _dashboardRepository.widgetKinds(server);
    return switch (result) {
      Ok(:final value) => Result.ok([...value]..sort()),
      Error(:final error) => Result.error(error),
    };
  }

  /// Adds the widget right away: the server stores it in the desktop grid
  /// and the phone layout. Here it joins the end of the layout in the
  /// chosen size, so the user sees it and can still arrange it before
  /// *Done*, which stores the size in the phone layout.
  Future<Result<void>> _add(GalleryChoice choice) async {
    final server = _serverRepository.current;
    if (server == null) return const Result.error(NotConnectedException());
    final result = await _dashboardRepository.addWidget(
      server,
      tabId,
      choice.kind,
      desktopRows: _desktopRows,
    );
    switch (result) {
      case Ok(:final value):
        _desktopRows += addedWidgetRows;
        _update([..._items, PhoneLayoutItem(widget: value, size: choice.size)]);
        return const Result.ok(null);
      case Error(:final error):
        return Result.error(error);
    }
  }

  @override
  void dispose() {
    // The snack bar's undo may still be tapped after the edit mode closed.
    _beforeShorten = null;
    save.dispose();
    reset.dispose();
    kinds.dispose();
    add.dispose();
    super.dispose();
  }
}
