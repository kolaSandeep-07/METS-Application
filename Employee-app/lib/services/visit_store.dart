import 'package:material_ui/material_ui.dart';

import '../models/visit.dart';
import 'api_service.dart';

class VisitStore extends ChangeNotifier {
  VisitStore._();

  static final instance = VisitStore._();

  final ValueNotifier<List<Visit>> visits = ValueNotifier<List<Visit>>([]);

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
      final api = ApiService.instance;
      final response = await api.getVisits();
      List<Map<String, dynamic>> customers = [];
      List<Map<String, dynamic>> retailers = [];
      try {
        final parties = await Future.wait([
          api.getCustomers(),
          api.getRetailers(),
        ]);
        customers = parties[0];
        retailers = parties[1];
      } catch (_) {
        // Keep visit history usable even if the party directory is temporarily unavailable.
      }
      final customerNames = {
        for (final item in customers)
          item['id'].toString(): item['name']?.toString() ?? '',
      };
      final retailerNames = {
        for (final item in retailers)
          item['id'].toString(): item['shop_name']?.toString() ?? '',
      };
      final loadedVisits = response
          .map(
            (item) => Visit.fromBackendJson(
              item,
              customerName: customerNames[item['customer_id']?.toString()],
              retailerName: retailerNames[item['retailer_id']?.toString()],
            ),
          )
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
