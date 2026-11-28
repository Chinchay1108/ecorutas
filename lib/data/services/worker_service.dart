import 'package:flutter/foundation.dart';
import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../models/attendance_model.dart';
import '../models/shift_model.dart';
import 'driver_location_service.dart';

class WorkerService {
  // Estado reactivo global del turno: 'Pendiente', 'En Curso', 'Finalizado'
  static final ValueNotifier<String> shiftStatusNotifier = ValueNotifier<String>('Pendiente');

  // Estado reactivo de si la cuadrilla completa ha marcado asistencia
  static final ValueNotifier<bool> crewAttendanceReadyNotifier = ValueNotifier<bool>(true);

  static Future<AttendanceStatus> getAttendanceToday() async {
    final response = await ApiClient.get(ApiConfig.workerAttendanceToday);
    return AttendanceStatus.fromJson(response);
  }

  static Future<Map<String, dynamic>> markAttendance() async {
    return await ApiClient.post(ApiConfig.workerMarkAttendance);
  }

  static Future<List<AttendanceHistoryItem>> getAttendanceHistory() async {
    final response = await ApiClient.get(ApiConfig.workerAttendanceHistory);
    final list = response['data'] as List<dynamic>? ?? [];
    return list.map((e) => AttendanceHistoryItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<ShiftAssignment> getShiftToday() async {
    final response = await ApiClient.get(ApiConfig.workerShiftToday);
    final shift = ShiftAssignment.fromJson(response);
    shiftStatusNotifier.value = shift.estadoTurnoPersonal;
    crewAttendanceReadyNotifier.value = shift.todaCuadrillaPresente;
    if (shift.estadoCamion != 'En Curso' && DriverLocationService.isTransmitting) {
      DriverLocationService.stopTracking();
    }
    return shift;
  }

  static Future<Map<String, dynamic>> startShift({double? lat, double? lng}) async {
    final Map<String, dynamic> body = {};
    if (lat != null && lng != null) {
      body['lat'] = lat;
      body['lng'] = lng;
    }
    final res = await ApiClient.post(ApiConfig.workerStartShift, body: body.isNotEmpty ? body : null);
    shiftStatusNotifier.value = 'En Curso';
    return res;
  }

  static Future<Map<String, dynamic>> finishShift() async {
    DriverLocationService.stopTracking();
    final res = await ApiClient.post(ApiConfig.workerFinishShift);
    DriverLocationService.stopTracking();
    shiftStatusNotifier.value = 'Finalizado';
    return res;
  }

  static Future<List<Map<String, dynamic>>> getWorkerSchedules() async {
    final response = await ApiClient.get(ApiConfig.workerSchedules);
    final list = response['data'] as List<dynamic>? ?? [];
    return list.map((e) => e as Map<String, dynamic>).toList();
  }
}
