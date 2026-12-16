
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

class ApiClient {
  static Future<dynamic> get(String path) async {
    return _send('GET', path);
  }

  static Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _send('POST', path, body: body);
  }

  static Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _send('PATCH', path, body: body);
  }

  static Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await AuthService.getToken();

    final uri = Uri.parse('${AuthService.baseUrl}$path');

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    late http.Response response;

    try {
      switch (method) {
        case 'GET':
          response = await http.get(uri, headers: headers);
          break;

        case 'POST':
          response = await http.post(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
          break;

        case 'PATCH':
          response = await http.patch(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
          break;

        default:
          throw Exception('Unsupported HTTP method: $method');
      }
    } on SocketException {
      throw Exception(
        'Cannot connect to backend. Check whether the server is running.',
      );
    } on http.ClientException {
      throw Exception('Network request failed. Please try again.');
    }

    if (response.statusCode == 204 || response.body.isEmpty) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return null;
      }
    }

    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = response.body;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'Request failed (${response.statusCode}).';

      if (data is Map) {
        message = (data['detail'] ?? data['message'] ?? message).toString();
      } else if (data is String && data.isNotEmpty) {
        message = data;
      }

      throw Exception(message);
    }

    return data;
  }
}
