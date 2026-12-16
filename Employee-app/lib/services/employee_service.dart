
import 'api_client.dart';

class EmployeeService {
  // 1. Get currently logged-in user
  static Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await ApiClient.get('/auth/me');
    return Map<String, dynamic>.from(response);
  }

  // 2. Get employee profile
  static Future<Map<String, dynamic>> getMyProfile() async {
    final response = await ApiClient.get('/employees/me');
    return Map<String, dynamic>.from(response);
  }

  // 3. Employee check-in
  static Future<Map<String, dynamic>> checkIn({
    required double latitude,
    required double longitude,
    String? photoUrl,
  }) async {
    final response = await ApiClient.post(
      '/attendance/check-in',
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'photo_url': photoUrl,
      },
    );

    return Map<String, dynamic>.from(response);
  }

  // 4. Employee check-out
  static Future<Map<String, dynamic>> checkOut({
    required double latitude,
    required double longitude,
    String? photoUrl,
  }) async {
    final response = await ApiClient.post(
      '/attendance/check-out',
      body: {
        'latitude': latitude,
        'longitude': longitude,
        'photo_url': photoUrl,
      },
    );

    return Map<String, dynamic>.from(response);
  }

  // 5. Get employee attendance history
  static Future<List<dynamic>> getAttendanceHistory() async {
    final response = await ApiClient.get('/attendance/my-history');
    return List<dynamic>.from(response);
  }
}
