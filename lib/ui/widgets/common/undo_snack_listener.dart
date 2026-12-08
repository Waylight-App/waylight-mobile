import 'package:material_ui/material_ui.dart';

import 'package:waylight_mobile/ui/core/localization.dart';
import 'package:waylight_mobile/utils/deferred_actions.dart';

/// Offers to undo a quick action of a widget in a snack bar (#352).
///
/// Like the error snack bar it listens to the view model and takes what it
/// has to say once. TalkBack announces the snack bar; it closes on its own
/// after [window], also with TalkBack on, because the action is sent then.
/// It also closes with this widget and when the app is paused: the waiting
/// actions are sent then ([flush]), so there is nothing left to undo.
class UndoSnackListener extends StatefulWidget {
  /// Creates the listener.
  const UndoSnackListener({
    required this.listenable,
    required this.takeOffer,
    required this.flush,
    required this.child,
    this.window = DeferredActions.defaultWindow,
    super.key,
  });

  /// The view model.
  final Listenable listenable;

  /// Returns the offer once, then `null`.
  final UndoOffer? Function() takeOffer;

  /// Sends the actions that still wait for their undo.
  final Future<void> Function() flush;

  /// The widget's content.
  final Widget child;

  /// How long the snack bar stays.
  final Duration window;

  @override
  State<UndoSnackListener> createState() => _UndoSnackListenerState();
}

class _UndoSnackListenerState extends State<UndoSnackListener> {
  late final AppLifecycleListener _lifecycle;
  ScaffoldMessengerState? _messenger;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _shown;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_show);
    // A paused app may be killed before the undo time is over.
    _lifecycle = AppLifecycleListener(
      onPause: () {
        _hide();
        widget.flush().ignore();
      },
    );
  }

  @override
  void didUpdateWidget(UndoSnackListener old) {
    super.didUpdateWidget(old);
    if (old.listenable != widget.listenable) {
      old.listenable.removeListener(_show);
      widget.listenable.addListener(_show);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_show);
    _lifecycle.dispose();
    // The messenger cannot rebuild while the tree is being torn down.
    WidgetsBinding.instance.addPostFrameCallback((_) => _hide());
    super.dispose();
  }

  // Only while the offer of this widget is open. Messages waiting behind it
  // stay; an offer that is not on screen yet can only be dropped with all.
  void _hide() {
    final messenger = _messenger;
    if (_shown == null || messenger == null || !messenger.mounted) return;
    _shown = null;
    if (_visible) {
      messenger.hideCurrentSnackBar();
    } else {
      messenger.clearSnackBars();
    }
  }

  void _show() {
    final offer = widget.takeOffer();
    if (offer == null || !mounted) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    _visible = false;
    final shown = messenger.showSnackBar(
      SnackBar(
        content: Text(switch (offer.action) {
          QuickAction.tickedOff => l10n.quickTickedOff(offer.name),
          QuickAction.removed => l10n.quickRemoved(offer.name),
        }),
        duration: widget.window,
        persist: false,
        onVisible: () => _visible = true,
        action: SnackBarAction(label: l10n.quickUndo, onPressed: offer.undo),
      ),
    );
    _messenger = messenger;
    _shown = shown;
    shown.closed.whenComplete(() {
      if (_shown == shown) _shown = null;
    }).ignore();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
