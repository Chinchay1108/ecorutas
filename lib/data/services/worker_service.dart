import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../models/attendance_model.dart';
import '../models/shift_model.dart';

class WorkerService {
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
    return ShiftAssignment.fromJson(response);
  }

  static Future<Map<String, dynamic>> startShift() async {
    return await ApiClient.post(ApiConfig.workerStartShift);
  }

  static Future<Map<String, dynamic>> finishShift() async {
    return await ApiClient.post(ApiConfig.workerFinishShift);
  }
}
