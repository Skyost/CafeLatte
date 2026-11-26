import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the agenda shows a week rather than a day, remembered on this device.
final NotifierProvider<WeeklyAgenda, bool> weeklyAgendaProvider = NotifierProvider<WeeklyAgenda, bool>(WeeklyAgenda.new);

/// The agenda range chosen on this device.
class WeeklyAgenda extends Notifier<bool> {
  @override
  bool build() => ref.watch(workspaceProvider.select((w) => w.ready)) && ref.read(workspaceProvider).store.weeklyAgenda;

  /// Remembers the chosen range.
  void choose({required bool weekly}) {
    ref.read(workspaceProvider).store.setWeeklyAgenda(weekly);
    state = weekly;
  }
}
