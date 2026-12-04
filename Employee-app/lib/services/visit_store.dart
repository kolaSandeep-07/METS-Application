import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';
import 'mock_data.dart';

/// One shared place that holds the list of visits while the app runs.
///
/// Why? When you submit a new visit on the form screen, the Visits list
/// and the Home screen must both update. A ValueNotifier holds a value and
/// notifies every ValueListenableBuilder that is listening when it changes.
/// (This is the simplest kind of "state management" in Flutter. Bigger apps
/// often use packages like Provider or Riverpod — same idea.)
///
/// Backend later: add() and update() would also POST/PUT to the FastAPI
/// server, and the initial list would come from GET /visits.
class VisitStore {
  VisitStore._();

  /// The single shared instance ("singleton"): use VisitStore.instance.
  static final instance = VisitStore._();

  final ValueNotifier<List<Visit>> visits = ValueNotifier(
    List.of(MockData.visits),
  );

  int _nextNumber = 2292;

  /// Next temporary id, e.g. "FV-2292". The backend will assign real ids.
  String newId() => 'FV-${_nextNumber++}';

  Visit? byId(String id) {
    for (final v in visits.value) {
      if (v.id == id) return v;
    }
    return null;
  }

  /// Add a new visit at the top of the list.
  void add(Visit visit) => visits.value = [visit, ...visits.value];

  /// Replace an existing visit (same id) with an updated copy.
  /// We build a NEW list on purpose: ValueNotifier only notifies listeners
  /// when its value is a different object.
  void update(Visit visit) => visits.value = [
    for (final v in visits.value) v.id == visit.id ? visit : v,
  ];
}
