class ActiveTruck {
  final int programacionDetalleId;
  final String turno;
  final int? vehiculoId;
  final String vehiculoPlaca;
  final String vehiculoModelo;
  final int? zonaId;
  final String zonaNombre;
  final String conductorNombre;
  final double lat;
  final double lng;
  final double velocidadKmh;
  final double rumbo;
  final String actualizadaEn;
  final String? horaInicioRecorrido;

  ActiveTruck({
    required this.programacionDetalleId,
    required this.turno,
    this.vehiculoId,
    required this.vehiculoPlaca,
    required this.vehiculoModelo,
    this.zonaId,
    required this.zonaNombre,
    required this.conductorNombre,
    required this.lat,
    required this.lng,
    required this.velocidadKmh,
    required this.rumbo,
    required this.actualizadaEn,
    this.horaInicioRecorrido,
  });

  factory ActiveTruck.fromJson(Map<String, dynamic> json) {
    return ActiveTruck(
      programacionDetalleId: json['programacion_detalle_id'] as int? ?? 0,
      turno: json['turno'] as String? ?? '',
      vehiculoId: json['vehiculo_id'] as int?,
      vehiculoPlaca: json['vehiculo_placa'] as String? ?? '',
      vehiculoModelo: json['vehiculo_modelo'] as String? ?? '',
      zonaId: json['zona_id'] as int?,
      zonaNombre: json['zona_nombre'] as String? ?? '',
      conductorNombre: json['conductor_nombre'] as String? ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      velocidadKmh: (json['velocidad_kmh'] as num?)?.toDouble() ?? 0.0,
      rumbo: (json['rumbo'] as num?)?.toDouble() ?? 0.0,
      actualizadaEn: json['ubicacion_actualizada_en'] as String? ?? '',
      horaInicioRecorrido: json['hora_inicio_recorrido'] as String?,
    );
  }
}
