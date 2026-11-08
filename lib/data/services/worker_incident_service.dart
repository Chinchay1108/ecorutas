import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/worker_incident_model.dart';

/// Servicio para registrar y consultar novedades e incidencias de trabajadores en ruta.
/// Mantiene sincronía con el flujo operativo del turno.
class WorkerIncidentService {
  // Lista dinámica de incidencias registradas en la sesión (inicia vacía en producción)
  static final List<WorkerIncident> _incidents = [];

  static final ValueNotifier<List<WorkerIncident>> incidentsNotifier =
      ValueNotifier<List<WorkerIncident>>(List.unmodifiable(_incidents));

  static List<WorkerIncident> get incidents => List.unmodifiable(_incidents);

  static void addIncident(WorkerIncident incident) {
    _incidents.insert(0, incident);
    incidentsNotifier.value = List.unmodifiable(_incidents);
  }

  static Future<WorkerIncident> reportIncident({
    required String tipo,
    required String descripcion,
    double? lat,
    double? lng,
    String? photoPath,
    String? route,
    bool critical = false,
  }) async {
    final now = DateTime.now();
    final timeStr = DateFormat('hh:mm a').format(now);

    final incident = WorkerIncident(
      id: 'inc-${DateTime.now().millisecondsSinceEpoch}',
      tipo: tipo,
      descripcion: descripcion,
      hora: timeStr,
      lat: lat,
      lng: lng,
      estado: 'en_revision',
      author: 'Carlos Ruiz',
      tag: tipo,
      route: route,
      photo: photoPath != null,
      photoPath: photoPath,
      critical: critical,
      resolved: false,
    );

    addIncident(incident);
    return incident;
  }
}
