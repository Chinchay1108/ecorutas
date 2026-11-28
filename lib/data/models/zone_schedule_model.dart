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
    final rawDiasIso = json['dias_iso'];
    final List<dynamic> diasIsoList = rawDiasIso is List
        ? rawDiasIso
        : (rawDiasIso is Map ? rawDiasIso.values.toList() : const []);

    final rawDiasLabels = json['dias_labels'];
    final List<dynamic> diasLabelsList = rawDiasLabels is List
        ? rawDiasLabels
        : (rawDiasLabels is Map ? rawDiasLabels.values.toList() : const []);

    final rawTurnos = json['turnos'];
    final List<dynamic> turnosList = rawTurnos is List
        ? rawTurnos
        : (rawTurnos is Map ? rawTurnos.values.toList() : const []);

    return ZoneSchedule(
      zonaId: (json['zona_id'] as num?)?.toInt() ?? 0,
      zonaNombre: json['zona_nombre']?.toString() ?? '',
      zonaCodigo: json['zona_codigo']?.toString() ?? '',
      diasIso: diasIsoList.map((e) => int.tryParse(e.toString()) ?? 0).where((d) => d > 0).toList(),
      diasLabels: diasLabelsList.map((e) => e.toString()).toList(),
      turnos: turnosList
          .whereType<Map<String, dynamic>>()
          .map((e) => ZoneShiftInfo.fromJson(e))
          .toList(),
      estadoHoy: json['estado_hoy']?.toString() ?? 'Sin servicio',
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
