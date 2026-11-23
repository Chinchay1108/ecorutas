import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../models/worker_incident_model.dart';

/// Servicio para registrar y consultar novedades e incidencias de trabajadores en ruta.
/// Mantiene sincronía con el backend y soporte ante fallas de conectividad.
class WorkerIncidentService {
  static final List<WorkerIncident> _incidents = [];

  static final ValueNotifier<List<WorkerIncident>> incidentsNotifier =
      ValueNotifier<List<WorkerIncident>>(List.unmodifiable(_incidents));

  static List<WorkerIncident> get incidents => List.unmodifiable(_incidents);

  static void addIncident(WorkerIncident incident) {
    _incidents.insert(0, incident);
    incidentsNotifier.value = List.unmodifiable(_incidents);
  }

  /// Carga el historial de novedades reportadas desde la API
  static Future<void> fetchIncidents({int? programacionDetalleId}) async {
    try {
      String url = ApiConfig.workerIncidents;
      if (programacionDetalleId != null) {
        url += '?programacion_detalle_id=$programacionDetalleId';
      }

      final response = await ApiClient.get(url);
      if (response['success'] == true && response['data'] is List) {
        final list = (response['data'] as List)
            .map((item) => WorkerIncident.fromJson(item as Map<String, dynamic>))
            .toList();

        _incidents.clear();
        _incidents.addAll(list);
        incidentsNotifier.value = List.unmodifiable(_incidents);
      }
    } catch (_) {
      // Si no hay red, conserva la lista en memoria
    }
  }

  /// Reporta una nueva incidencia persistiendo en el backend y en la UI
  static Future<WorkerIncident> reportIncident({
    required String tipo,
    required String descripcion,
    double? lat,
    double? lng,
    String? photoPath,
    String? route,
    int? programacionDetalleId,
    bool critical = false,
  }) async {
    final now = DateTime.now();
    final timeStr = DateFormat('hh:mm a').format(now);

    final String dynamicAuthor = _resolveUserName();

    WorkerIncident incident = WorkerIncident(
      id: 'inc-${DateTime.now().millisecondsSinceEpoch}',
      tipo: tipo,
      descripcion: descripcion,
      hora: timeStr,
      lat: lat,
      lng: lng,
      estado: 'en_revision',
      author: dynamicAuthor,
      tag: tipo,
      route: route,
      photo: photoPath != null,
      photoPath: photoPath,
      critical: critical,
      resolved: false,
    );

    // Sincronizar obligatoriamente con el backend
    try {
      if (photoPath != null && await File(photoPath).exists()) {
        final res = await ApiClient.postMultipart(
          ApiConfig.workerIncidents,
          fields: {
            'tipo': tipo,
            'descripcion': descripcion,
            if (lat != null) 'lat': lat.toString(),
            if (lng != null) 'lng': lng.toString(),
            if (route != null) 'route': route,
            if (programacionDetalleId != null) 'programacion_detalle_id': programacionDetalleId.toString(),
            'author': dynamicAuthor,
            'critical': critical ? '1' : '0',
          },
          fileField: 'foto',
          file: File(photoPath),
        );

        if (res['data'] is Map<String, dynamic>) {
          incident = WorkerIncident.fromJson(res['data'] as Map<String, dynamic>);
        }
      } else {
        final res = await ApiClient.post(
          ApiConfig.workerIncidents,
          body: {
            'tipo': tipo,
            'descripcion': descripcion,
            'lat': lat,
            'lng': lng,
            'route': route,
            'programacion_detalle_id': programacionDetalleId,
            'author': dynamicAuthor,
            'critical': critical,
          },
        );

        if (res['data'] is Map<String, dynamic>) {
          incident = WorkerIncident.fromJson(res['data'] as Map<String, dynamic>);
        }
      }

      addIncident(incident);
      return incident;
    } catch (e) {
      debugPrint('Error registrando incidencia en el servidor: $e');
      rethrow;
    }
  }

  static String _resolveUserName() {
    final user = SessionStorage.user;
    if (user == null) return 'Personal de Cuadrilla';

    if (user['nombre_completo'] != null && user['nombre_completo'].toString().trim().isNotEmpty) {
      return user['nombre_completo'].toString().trim();
    }

    final nombres = user['nombres']?.toString() ?? '';
    final apellidos = user['apellidos']?.toString() ?? '';
    final full = '$nombres $apellidos'.trim();
    return full.isNotEmpty ? full : 'Personal de Cuadrilla';
  }
}
