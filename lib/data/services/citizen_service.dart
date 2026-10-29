import '../../core/config/api_config.dart';
import '../../core/network/api_client.dart';
import '../models/active_truck_model.dart';
import '../models/shift_model.dart';
import '../models/zone_schedule_model.dart';

class CitizenService {
  static Future<List<ShiftZone>> getZones() async {
    final response = await ApiClient.get(ApiConfig.citizenZones);
    final list = response['data'] as List<dynamic>? ?? [];
    return list.map((e) => ShiftZone.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<DetectedZoneResult?> detectZone(double lat, double lng) async {
    try {
      final response = await ApiClient.get(ApiConfig.citizenDetectZone(lat, lng));
      return DetectedZoneResult.fromJson(response);
    } catch (_) {
      return null;
    }
  }

  static Future<List<ZoneSchedule>> getSchedules() async {
    final response = await ApiClient.get(ApiConfig.citizenSchedules);
    final list = response['data'] as List<dynamic>? ?? [];
    return list.map((e) => ZoneSchedule.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<Map<String, dynamic>> getZoneScheduleDetail(int zonaId) async {
    return await ApiClient.get(ApiConfig.citizenZoneScheduleDetail(zonaId));
  }

  static Future<List<ActiveTruck>> getActiveTrucks({int? zonaId}) async {
    var url = ApiConfig.citizenActiveTrucks;
    if (zonaId != null) {
      url += '?zona_id=$zonaId';
    }
    final response = await ApiClient.get(url);
    final list = response['data'] as List<dynamic>? ?? [];
    return list.map((e) => ActiveTruck.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<Map<String, dynamic>> getTruckDetail(int programacionDetalleId) async {
    return await ApiClient.get(ApiConfig.citizenTruckDetail(programacionDetalleId));
  }
}
