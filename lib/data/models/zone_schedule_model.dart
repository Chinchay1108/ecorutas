import 'shift_model.dart';

class ZoneShiftInfo {
  final String nombre;
  final String horaInicio;
  final String horaFin;
  final String color;

  ZoneShiftInfo({
    required this.nombre,
    required this.horaInicio,
    required this.horaFin,
    required this.color,
  });

  factory ZoneShiftInfo.fromJson(Map<String, dynamic> json) {
    return ZoneShiftInfo(
      nombre: json['nombre'] as String? ?? '',
      horaInicio: json['hora_inicio'] as String? ?? '',
      horaFin: json['hora_fin'] as String? ?? '',
      color: json['color'] as String? ?? '#16a34a',
    );
  }
}

class ZoneSchedule {
  final int zonaId;
  final String zonaNombre;
  final String zonaCodigo;
  final List<int> diasIso;
  final List<String> diasLabels;
  final List<ZoneShiftInfo> turnos;
  final String estadoHoy;
  final bool tieneServicioHoy;
  final bool camionEnCurso;

  ZoneSchedule({
    required this.zonaId,
    required this.zonaNombre,
    required this.zonaCodigo,
    required this.diasIso,
    required this.diasLabels,
    required this.turnos,
    required this.estadoHoy,
    required this.tieneServicioHoy,
    required this.camionEnCurso,
  });

  factory ZoneSchedule.fromJson(Map<String, dynamic> json) {
    return ZoneSchedule(
      zonaId: json['zona_id'] as int? ?? 0,
      zonaNombre: json['zona_nombre'] as String? ?? '',
      zonaCodigo: json['zona_codigo'] as String? ?? '',
      diasIso: (json['dias_iso'] as List<dynamic>? ?? []).map((e) => e as int).toList(),
      diasLabels: (json['dias_labels'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      turnos: (json['turnos'] as List<dynamic>? ?? [])
          .map((e) => ZoneShiftInfo.fromJson(e as Map<String, dynamic>))
          .toList(),
      estadoHoy: json['estado_hoy'] as String? ?? 'Sin servicio',
      tieneServicioHoy: json['tiene_servicio_hoy'] as bool? ?? false,
      camionEnCurso: json['camion_en_curso'] as bool? ?? false,
    );
  }
}

class DetectedZoneResult {
  final ShiftZone zona;
  final Map<String, dynamic>? servicioHoy;

  DetectedZoneResult({
    required this.zona,
    this.servicioHoy,
  });

  factory DetectedZoneResult.fromJson(Map<String, dynamic> json) {
    return DetectedZoneResult(
      zona: ShiftZone.fromJson(json['zona'] as Map<String, dynamic>),
      servicioHoy: json['servicio_hoy'] as Map<String, dynamic>?,
    );
  }
}
