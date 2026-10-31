class AttendanceRecord {
  final int id;
  final String hora;
  final String hora24h;
  final String tipo;
  final String turno;
  final String estado;

  AttendanceRecord({
    required this.id,
    required this.hora,
    required this.hora24h,
    required this.tipo,
    required this.turno,
    required this.estado,
  });

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: json['id'] as int? ?? 0,
      hora: json['hora'] as String? ?? '',
      hora24h: json['hora_24h'] as String? ?? '',
      tipo: json['tipo'] as String? ?? '',
      turno: json['turno'] as String? ?? '',
      estado: json['estado'] as String? ?? '',
    );
  }
}

class AttendanceStatus {
  final String fecha;
  final String horaActual;
  final bool contractActive;
  final String contractMessage;
  final int registrosCount;
  final String nextType; // 'Entrada', 'Salida', 'Completado'
  final String jornadaStatus;
  final String estadoMensaje;
  final String turnoSugerido;
  final List<AttendanceRecord> registrosHoy;

  AttendanceStatus({
    required this.fecha,
    required this.horaActual,
    required this.contractActive,
    required this.contractMessage,
    required this.registrosCount,
    required this.nextType,
    required this.jornadaStatus,
    this.estadoMensaje = '',
    required this.turnoSugerido,
    required this.registrosHoy,
  });

  factory AttendanceStatus.fromJson(Map<String, dynamic> json) {
    return AttendanceStatus(
      fecha: json['fecha'] as String? ?? '',
      horaActual: json['hora_actual'] as String? ?? '',
      contractActive: json['contrato_vigente'] as bool? ?? false,
      contractMessage: json['contrato_mensaje'] as String? ?? '',
      registrosCount: json['registros_count'] as int? ?? 0,
      nextType: json['siguiente_tipo'] as String? ?? 'Entrada',
      jornadaStatus: json['estado_jornada'] as String? ?? '',
      estadoMensaje: json['estado_mensaje'] as String? ?? '',
      turnoSugerido: json['turno_sugerido'] as String? ?? '',
      registrosHoy: (json['registros_hoy'] as List<dynamic>? ?? [])
          .map((e) => AttendanceRecord.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AttendanceHistoryItem {
  final int id;
  final String fecha;
  final String fechaIso;
  final String hora;
  final String tipo;
  final String turno;
  final String estado;

  AttendanceHistoryItem({
    required this.id,
    required this.fecha,
    required this.fechaIso,
    required this.hora,
    required this.tipo,
    required this.turno,
    required this.estado,
  });

  factory AttendanceHistoryItem.fromJson(Map<String, dynamic> json) {
    return AttendanceHistoryItem(
      id: json['id'] as int? ?? 0,
      fecha: json['fecha'] as String? ?? '',
      fechaIso: json['fecha_iso'] as String? ?? '',
      hora: json['hora'] as String? ?? '',
      tipo: json['tipo'] as String? ?? '',
      turno: json['turno'] as String? ?? '',
      estado: json['estado'] as String? ?? '',
    );
  }
}
