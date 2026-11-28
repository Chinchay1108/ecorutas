class ShiftRoutePoint {
  final int id;
  final int orden;
  final String tipo;
  final String direccion;
  final double lat;
  final double lng;

  ShiftRoutePoint({
    required this.id,
    required this.orden,
    required this.tipo,
    required this.direccion,
    required this.lat,
    required this.lng,
  });

  factory ShiftRoutePoint.fromJson(Map<String, dynamic> json) {
    return ShiftRoutePoint(
      id: json['id'] as int? ?? 0,
      orden: json['orden'] as int? ?? 0,
      tipo: json['tipo'] as String? ?? 'paso',
      direccion: json['direccion'] as String? ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ShiftRoute {
  final int id;
  final String nombre;
  final String codigo;
  final int? distanciaM;
  final int? duracionS;
  final String? polyline;
  final List<ShiftRoutePoint> puntos;

  ShiftRoute({
    required this.id,
    required this.nombre,
    required this.codigo,
    this.distanciaM,
    this.duracionS,
    this.polyline,
    required this.puntos,
  });

  factory ShiftRoute.fromJson(Map<String, dynamic> json) {
    return ShiftRoute(
      id: json['id'] as int? ?? 0,
      nombre: json['nombre'] as String? ?? '',
      codigo: json['codigo'] as String? ?? '',
      distanciaM: json['distancia_m'] as int?,
      duracionS: json['duracion_s'] as int?,
      polyline: json['polyline'] as String?,
      puntos: (json['puntos'] as List<dynamic>? ?? [])
          .map((e) => ShiftRoutePoint.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static List<Map<String, double>> decodePolyline(String encoded) {
    List<Map<String, double>> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add({'lat': lat / 1E5, 'lng': lng / 1E5});
    }
    return points;
  }
}

class ShiftZone {
  final int id;
  final String nombre;
  final String codigo;
  final String? perimetroGeoJson;
  final List<ShiftRoute> rutas;

  ShiftZone({
    required this.id,
    required this.nombre,
    required this.codigo,
    this.perimetroGeoJson,
    required this.rutas,
  });

  factory ShiftZone.fromJson(Map<String, dynamic> json) {
    return ShiftZone(
      id: json['id'] as int? ?? 0,
      nombre: json['nombre'] as String? ?? '',
      codigo: json['codigo'] as String? ?? '',
      perimetroGeoJson: json['perimetro_geojson'] as String?,
      rutas: (json['rutas'] as List<dynamic>? ?? [])
          .map((e) => ShiftRoute.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ShiftAssignment {
  final bool hasSchedule;
  final String? message;
  final int? detalleId;
  final String fecha;
  final String turno;
  final String horarioTurno;
  final String colorTurno;
  final String estadoCamion;
  final String rolEnTurno;
  final bool isDriver;
  final String estadoTurnoPersonal; // 'Pendiente', 'En Curso', 'Finalizado'
  final String? horaInicioPersonal;
  final String? horaFinPersonal;
  final bool entradaMarcada;
  final String? asistenciaEntradaHora;
  final bool puedeIniciarTurno;
  final Map<String, dynamic>? vehiculo;
  final Map<String, dynamic>? conductor;
  final List<Map<String, dynamic>> ayudantes;
  final ShiftZone? zona;
  final double? ultimaLat;
  final double? ultimaLng;
  final bool enHorarioInicio;
  final String? mensajeHorarioInicio;

  ShiftAssignment({
    required this.hasSchedule,
    this.message,
    this.detalleId,
    this.fecha = '',
    this.turno = '',
    this.horarioTurno = '',
    this.colorTurno = '#16a34a',
    this.estadoCamion = '',
    this.rolEnTurno = '',
    this.isDriver = false,
    this.estadoTurnoPersonal = 'Pendiente',
    this.horaInicioPersonal,
    this.horaFinPersonal,
    this.entradaMarcada = false,
    this.asistenciaEntradaHora,
    this.puedeIniciarTurno = false,
    this.vehiculo,
    this.conductor,
    this.ayudantes = const [],
    this.zona,
    this.ultimaLat,
    this.ultimaLng,
    this.enHorarioInicio = true,
    this.mensajeHorarioInicio,
  });

  int? get id => detalleId;

  /// Evalúa si el turno ya se encuentra dentro de la ventana de inicio permitida
  /// (desde 15 minutos antes de la hora de inicio del turno).
  bool get estaEnVentanaDeInicio {
    if (estadoCamion == 'En Curso' || estadoTurnoPersonal == 'En Curso') return true;
    if (!enHorarioInicio) return false;
    if (horarioTurno.contains('-')) {
      try {
        final iniStr = horarioTurno.split('-').first.trim();
        final parts = iniStr.split(':');
        if (parts.length >= 2) {
          final h = int.parse(parts[0]);
          final m = int.parse(parts[1]);
          final now = DateTime.now();
          DateTime baseDate = now;
          if (fecha.isNotEmpty) {
            final parsedDate = DateTime.tryParse(fecha);
            if (parsedDate != null) {
              baseDate = parsedDate;
            }
          }
          final scheduledStart = DateTime(baseDate.year, baseDate.month, baseDate.day, h, m);
          final allowedStart = scheduledStart.subtract(const Duration(minutes: 15));
          if (now.isBefore(allowedStart)) {
            return false;
          }
        }
      } catch (_) {}
    }
    return true;
  }

  bool get todaCuadrillaPresente {
    if (!entradaMarcada) return false;
    if (ayudantes.isNotEmpty) {
      for (final a in ayudantes) {
        if (a['asistencia_marcada'] != true) {
          return false;
        }
      }
    }
    return true;
  }

  factory ShiftAssignment.fromJson(Map<String, dynamic> json) {
    final hasSched = json['tiene_programacion'] as bool? ?? false;
    if (!hasSched) {
      return ShiftAssignment(
        hasSchedule: false,
        message: json['message'] as String? ?? 'Sin turno programado para hoy.',
      );
    }

    final rawEstadoCamion = json['estado_camion'] as String? ?? '';
    String rawEstadoPersonal = json['estado_turno_personal'] as String? ?? 'Pendiente';
    if (rawEstadoCamion == 'En Curso' && rawEstadoPersonal == 'Pendiente') {
      rawEstadoPersonal = 'En Curso';
    } else if (rawEstadoCamion == 'Finalizado') {
      rawEstadoPersonal = 'Finalizado';
    }

    return ShiftAssignment(
      hasSchedule: true,
      detalleId: json['programacion_detalle_id'] as int?,
      fecha: json['fecha'] as String? ?? '',
      turno: json['turno'] as String? ?? '',
      horarioTurno: json['horario_turno'] as String? ?? '',
      colorTurno: json['color_turno'] as String? ?? '#16a34a',
      estadoCamion: rawEstadoCamion,
      rolEnTurno: json['rol_en_turno'] as String? ?? '',
      isDriver: json['es_conductor'] as bool? ?? false,
      estadoTurnoPersonal: rawEstadoPersonal,
      horaInicioPersonal: json['hora_inicio_personal'] as String?,
      horaFinPersonal: json['hora_fin_personal'] as String?,
      entradaMarcada: (json['asistencia_entrada_marcada'] as bool? ?? false) || rawEstadoCamion == 'En Curso',
      asistenciaEntradaHora: json['asistencia_entrada_hora'] as String?,
      puedeIniciarTurno: json['puede_iniciar_turno'] as bool? ?? false,
      vehiculo: json['vehiculo'] as Map<String, dynamic>?,
      conductor: json['conductor'] as Map<String, dynamic>?,
      ayudantes: (json['ayudantes'] as List<dynamic>? ?? [])
          .map((e) => e as Map<String, dynamic>)
          .toList(),
      zona: json['zona'] != null ? ShiftZone.fromJson(json['zona'] as Map<String, dynamic>) : null,
      ultimaLat: (json['ultima_lat'] as num?)?.toDouble(),
      ultimaLng: (json['ultima_lng'] as num?)?.toDouble(),
      enHorarioInicio: json['en_horario_inicio'] as bool? ?? true,
      mensajeHorarioInicio: json['mensaje_horario_inicio'] as String?,
    );
  }
}
