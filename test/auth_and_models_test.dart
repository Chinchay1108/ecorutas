import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecorutas/core/config/api_config.dart';
import 'package:ecorutas/core/storage/session_storage.dart';
import 'package:ecorutas/data/models/active_truck_model.dart';
import 'package:ecorutas/data/models/attendance_model.dart';
import 'package:ecorutas/data/models/auth_user.dart';
import 'package:ecorutas/data/models/shift_model.dart';
import 'package:ecorutas/data/models/zone_schedule_model.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SessionStorage.init();
  });

  test('ApiConfig produces correct base and production endpoints', () {
    expect(ApiConfig.login.contains('/auth/login'), isTrue);
    expect(ApiConfig.workerAttendanceToday.contains('/trabajador/asistencia/estado-hoy'), isTrue);
    expect(ApiConfig.citizenActiveTrucks.contains('/ciudadano/camiones-activos'), isTrue);
  });

  test('SessionStorage manages worker to citizen mode toggle', () async {
    await SessionStorage.saveSession(
      token: 'fake_jwt_token_123',
      accountType: 'trabajador',
      user: {
        'id': 10,
        'dni': '45892134',
        'nombre_completo': 'Carlos Mendoza',
        'nombres': 'Carlos',
        'apellidos': 'Mendoza',
        'email': 'carlos@ecorutas.pe',
        'tipo_personal': 'Conductor',
        'es_conductor': true,
      },
    );

    expect(SessionStorage.isLoggedIn, isTrue);
    expect(SessionStorage.isWorker, isTrue);
    expect(SessionStorage.accountType, 'trabajador');
    expect(SessionStorage.activeMode, 'trabajador');

    // Cambiar a modo ciudadano en un toque
    await SessionStorage.setActiveMode('ciudadano');
    expect(SessionStorage.activeMode, 'ciudadano');
    expect(SessionStorage.isWorker, isTrue); // Sigue siendo trabajador original

    // Volver a modo trabajador
    await SessionStorage.setActiveMode('trabajador');
    expect(SessionStorage.activeMode, 'trabajador');
  });

  test('AuthResponse and AuthUser deserialize correctly', () {
    final json = {
      'success': true,
      'message': 'Bienvenido',
      'token': 'tok_456',
      'account_type': 'trabajador',
      'es_trabajador': true,
      'puede_cambiar_modo': true,
      'user': {
        'id': 5,
        'dni': '87654321',
        'nombre_completo': 'Juan Perez',
        'nombres': 'Juan',
        'apellidos': 'Perez',
        'email': 'juan@ecorutas.pe',
        'telefono': '987111222',
        'tipo_personal': 'Conductor',
        'es_conductor': true,
        'licencia': 'A-IIb',
      },
    };

    final resp = AuthResponse.fromJson(json);
    expect(resp.success, isTrue);
    expect(resp.isWorker, isTrue);
    expect(resp.canSwitchMode, isTrue);
    expect(resp.user.isDriver, isTrue);
    expect(resp.user.fullName, 'Juan Perez');
  });

  test('ShiftAssignment and ActiveTruck deserialize correctly', () {
    final shiftJson = {
      'tiene_programacion': true,
      'programacion_detalle_id': 42,
      'fecha': '2026-10-29',
      'turno': 'Mañana',
      'horario_turno': '06:00 - 14:00',
      'color_turno': '#16a34a',
      'estado_camion': 'En Curso',
      'rol_en_turno': 'Conductor',
      'es_conductor': true,
      'estado_turno_personal': 'En Curso',
      'asistencia_entrada_marcada': true,
      'puede_iniciar_turno': false,
      'vehiculo': {
        'id': 3,
        'placa': 'EAC-204',
        'modelo': 'Volvo FMX',
      },
    };

    final shift = ShiftAssignment.fromJson(shiftJson);
    expect(shift.hasSchedule, isTrue);
    expect(shift.detalleId, 42);
    expect(shift.isDriver, isTrue);
    expect(shift.vehiculo?['placa'], 'EAC-204');

    final truckJson = {
      'programacion_detalle_id': 42,
      'turno': 'Mañana',
      'vehiculo_placa': 'EAC-204',
      'vehiculo_modelo': 'Volvo FMX',
      'zona_nombre': 'Chiclayo Centro',
      'conductor_nombre': 'Carlos Mendoza',
      'lat': -6.77137,
      'lng': -79.84088,
      'velocidad_kmh': 24.5,
      'rumbo': 180.0,
      'ubicacion_actualizada_en': 'Hace 5 segundos',
    };

    final truck = ActiveTruck.fromJson(truckJson);
    expect(truck.vehiculoPlaca, 'EAC-204');
    expect(truck.lat, -6.77137);
    expect(truck.velocidadKmh, 24.5);
  });

  test('AttendanceStatus deserializes correctly', () {
    final attJson = {
      'fecha': '2026-10-29',
      'hora_actual': '07:30:00',
      'contrato_vigente': true,
      'contrato_mensaje': 'Contrato activo y vigente.',
      'registros_count': 1,
      'siguiente_tipo': 'Salida',
      'estado_jornada': 'En Jornada',
      'turno_sugerido': 'Mañana',
      'registros_hoy': [
        {
          'id': 101,
          'hora': '06:05 AM',
          'hora_24h': '06:05:00',
          'tipo': 'Entrada',
          'turno': 'Mañana',
          'estado': 'Presente',
        }
      ],
    };

    final status = AttendanceStatus.fromJson(attJson);
    expect(status.contractActive, isTrue);
    expect(status.nextType, 'Salida');
    expect(status.registrosHoy.length, 1);
    expect(status.registrosHoy.first.tipo, 'Entrada');
  });

  test('ZoneSchedule deserializes correctly', () {
    final zoneJson = {
      'zona_id': 1,
      'zona_nombre': 'Sector 1 - Centro',
      'zona_codigo': 'Z-001',
      'dias_iso': [1, 3, 5],
      'dias_labels': ['Lun', 'Mié', 'Vie'],
      'turnos': [
        {
          'nombre': 'Mañana',
          'hora_inicio': '06:00',
          'hora_fin': '14:00',
          'color': '#16a34a',
        }
      ],
      'estado_hoy': 'En recorrido ahora',
      'tiene_servicio_hoy': true,
      'camion_en_curso': true,
    };

    final sched = ZoneSchedule.fromJson(zoneJson);
    expect(sched.zonaId, 1);
    expect(sched.diasIso, [1, 3, 5]);
    expect(sched.camionEnCurso, isTrue);
    expect(sched.turnos.first.nombre, 'Mañana');
  });
}
