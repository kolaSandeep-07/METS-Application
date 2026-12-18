
import 'package:flutter/foundation.dart';

import 'api_service.dart';

class EmployeeProfileStore extends ChangeNotifier {
  EmployeeProfileStore._();

  static final EmployeeProfileStore instance =
      EmployeeProfileStore._();

  Map<String, dynamic>? _profile;

  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? get profile => _profile;

  bool get isLoading => _isLoading;

  String? get error => _error;

  bool get hasProfile => _profile != null;

  // Employee details
  String get fullName =>
      _profile?['full_name']?.toString() ?? 'Employee';

  String get email =>
      _profile?['email']?.toString() ?? '';

  String get employeeCode =>
      _profile?['employee_code']?.toString() ?? '';

  String get mobile =>
      _profile?['mobile']?.toString() ?? '';

  String get territory =>
      _profile?['territory']?.toString() ?? '';

  String get teamName =>
      _profile?['team_name']?.toString() ?? '';

  String get teamLeadName =>
      _profile?['team_lead_name']?.toString() ?? '';

  String get dateOfJoining =>
      _profile?['date_of_joining']?.toString() ?? '';

  String get shiftStart =>
      _profile?['shift_start']?.toString() ?? '';

  String get shiftEnd =>
      _profile?['shift_end']?.toString() ?? '';

  int? get employeeId =>
      int.tryParse(_profile?['id']?.toString() ?? '');

  int? get userId =>
      int.tryParse(_profile?['user_id']?.toString() ?? '');

  bool get isActive =>
      _profile?['is_active'] == true;

  // Load authenticated employee profile from backend.
  Future<void> loadProfile({bool forceRefresh = false}) async {
    if (_isLoading) return;

    if (_profile != null && !forceRefresh) {
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _profile = await ApiService.instance.getEmployeeProfile();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Clear employee data when logging out.
  void clearProfile() {
    _profile = null;
    _error = null;
    _isLoading = false;
    notifyListeners();
  }
}
