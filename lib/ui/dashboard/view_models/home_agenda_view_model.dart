import 'package:flutter/foundation.dart';

import 'package:waylight_mobile/data/repositories/calendar/calendar_repository.dart';
import 'package:waylight_mobile/data/repositories/server/server_repository.dart';
import 'package:waylight_mobile/domain/models/agenda.dart';
import 'package:waylight_mobile/domain/models/api_exception.dart';
import 'package:waylight_mobile/utils/command.dart';
import 'package:waylight_mobile/utils/result.dart';

/// The state of the appointments block on the home tab (#350).
class HomeAgendaViewModel extends ChangeNotifier {
  /// Creates the view model and starts loading.
  HomeAgendaViewModel({
    required this._serverRepository,
    required this._calendarRepository,
    this._now = DateTime.now,
  }) {
    load = Command0(_load)..execute().ignore();
  }

  final ServerRepository _serverRepository;
  final CalendarRepository _calendarRepository;
  final DateTime Function() _now;

  /// Today's and tomorrow's appointments; run again to reload.
  late final Command0<Agenda> load;

  /// Days of the request: it counts from now, so tomorrow's late events
  /// need a day more than "two days".
  static const _requestDays = 3;

  Future<Result<Agenda>> _load() async {
    final server = _serverRepository.current;
    if (server == null) return const Result.error(NotConnectedException());
    final now = _now();
    return switch (await _calendarRepository.agenda(server, _requestDays)) {
      Ok(:final value) => Result.ok(Agenda.of(value, now)),
      Error(:final error) => Result.error(error),
    };
  }

  /// Whether [error] means no calendar is connected.
  static bool isNotConnected(Exception error) =>
      error is ApiException && error.failure == ApiFailure.notFound;

  @override
  void dispose() {
    load.dispose();
    super.dispose();
  }
}
