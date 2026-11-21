import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../storage/session_storage.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? errors;

  ApiException(this.message, {this.statusCode, this.errors});

  @override
  String toString() => message;
}

class ApiClient {
  static final http.Client _client = http.Client();

  static Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = SessionStorage.token;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Future<Map<String, dynamic>> get(String url) async {
    try {
      final response = await _client
          .get(Uri.parse(url), headers: _buildHeaders())
          .timeout(const Duration(seconds: ApiConfig.connectTimeoutSeconds));

      return _processResponse(response);
    } on SocketException {
      throw ApiException('No se pudo conectar al servidor. Verifique su conexion de red.');
    } on http.ClientException catch (e) {
      throw ApiException('Error de cliente HTTP: ${e.message}');
    }
  }

  static Future<Map<String, dynamic>> post(String url, {Map<String, dynamic>? body}) async {
    try {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: _buildHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: ApiConfig.connectTimeoutSeconds));

      return _processResponse(response);
    } on SocketException {
      throw ApiException('No se pudo conectar al servidor. Verifique su conexion de red.');
    } on http.ClientException catch (e) {
      throw ApiException('Error de cliente HTTP: ${e.message}');
    }
  }

  static Future<Map<String, dynamic>> put(String url, {Map<String, dynamic>? body}) async {
    try {
      final response = await _client
          .put(
            Uri.parse(url),
            headers: _buildHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: ApiConfig.connectTimeoutSeconds));

      return _processResponse(response);
    } on SocketException {
      throw ApiException('No se pudo conectar al servidor. Verifique su conexion de red.');
    } on http.ClientException catch (e) {
      throw ApiException('Error de cliente HTTP: ${e.message}');
    }
  }

  static Future<Map<String, dynamic>> postMultipart(
    String url, {
    Map<String, String>? fields,
    String? fileField,
    File? file,
  }) async {
    try {
      final request = http.MultipartRequest('POST', Uri.parse(url));
      final headers = _buildHeaders();
      headers.remove('Content-Type');
      request.headers.addAll(headers);

      if (fields != null) {
        request.fields.addAll(fields);
      }

      if (file != null && fileField != null && await file.exists()) {
        request.files.add(await http.MultipartFile.fromPath(fileField, file.path));
      }

      final streamed = await request.send().timeout(const Duration(seconds: ApiConfig.connectTimeoutSeconds));
      final response = await http.Response.fromStream(streamed);
      return _processResponse(response);
    } on SocketException {
      throw ApiException('No se pudo conectar al servidor. Verifique su conexion de red.');
    } on http.ClientException catch (e) {
      throw ApiException('Error de cliente HTTP: ${e.message}');
    }
  }

  static Map<String, dynamic> _processResponse(http.Response response) {
    Map<String, dynamic> data = {};
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        data = {'message': response.body};
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'] ?? 'Ocurrio un error inesperado (${response.statusCode})';
    final errors = data['errors'] is Map ? (data['errors'] as Map).cast<String, dynamic>() : null;

    throw ApiException(message.toString(), statusCode: response.statusCode, errors: errors);
  }
}
