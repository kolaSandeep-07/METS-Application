
import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';
import 'api_service.dart';

class VisitStore extends ChangeNotifier {
  VisitStore._();

  static final instance = VisitStore._();

  final ValueNotifier<List<Visit>> visits =
      ValueNotifier<List<Visit>>([]);

  bool isLoading = false;
  String? error;
  bool _hasLoaded = false;

  int _nextNumber = 1;

  String newId() => 'LOCAL-${_nextNumber++}';

  Future<void> loadVisits({bool forceRefresh = false}) async {
    if (isLoading) return;

    if (_hasLoaded && !forceRefresh) return;

    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final response = await ApiService.instance.getVisits();

      final loadedVisits = response
          .map(Visit.fromBackendJson)
          .toList();

      visits.value = loadedVisits;
      _hasLoaded = true;
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Visit? byId(String id) {
    for (final visit in visits.value) {
      if (visit.id == id) {
        return visit;
      }
    }

    return null;
  }

  void add(Visit visit) {
    visits.value = [visit, ...visits.value];
    notifyListeners();
  }

  void update(Visit visit) {
    visits.value = [
      for (final existing in visits.value)
        existing.id == visit.id ? visit : existing,
    ];

    notifyListeners();
  }

  void clear() {
    visits.value = [];
    _hasLoaded = false;
    error = null;
    isLoading = false;
    notifyListeners();
  }
}
