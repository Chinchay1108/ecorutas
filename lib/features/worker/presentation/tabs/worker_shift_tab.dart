import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/services/location_access.dart';
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../data/models/attendance_model.dart';
import '../../../../data/models/shift_model.dart';
import '../../../../data/services/driver_location_service.dart';
import '../../../../data/services/worker_service.dart';
import '../screens/worker_attendance_screen.dart';
import '../screens/worker_schedules_screen.dart';

class WorkerShiftTab extends StatefulWidget {
  final VoidCallback? onNavigateToAttendance;
  final VoidCallback? onNavigateToRoute;

  const WorkerShiftTab({
    super.key,
    this.onNavigateToAttendance,
    this.onNavigateToRoute,
  });

  @override
  State<WorkerShiftTab> createState() => _WorkerShiftTabState();
}

class _WorkerShiftTabState extends State<WorkerShiftTab> {
  ShiftAssignment? _shift;
  AttendanceStatus? _attendance;
  List<AttendanceHistoryItem> _history = [];
  List<Map<String, dynamic>> _allSchedules = [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _isActionLoading = false;
  bool _isMarkingAttendance = false;
  late final AppLifecycleListener _locationLifecycle;

  List<Map<String, dynamic>> _crewMembers = [];

  bool get isDriver => _shift?.isDriver ?? SessionStorage.isDriver;

  bool get _isConductorAttendanceMarked {
    if (_shift?.entradaMarcada == true || _shift?.estadoCamion == 'En Curso') return true;
    if (_attendance != null) {
      if (_attendance!.nextType.toLowerCase() == 'salida') return true;
      if (_attendance!.registrosHoy.any((r) => r.tipo.toLowerCase().contains('entrada'))) {
        return true;
      }
    }
    return SessionStorage.isAttendanceMarkedToday;
  }

  bool get _isCrewAttendanceComplete {
    if (isDriver && !_isConductorAttendanceMarked) return false;
    for (final m in _crewMembers) {
      if (m['asistencia'] != true) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _locationLifecycle = AppLifecycleListener(onResume: _resumeTracking);
    _loadData();
  }

  @override
  void dispose() {
    _locationLifecycle.dispose();
    super.dispose();
  }

  Future<void> _resumeTracking() async {
    final shift = _shift;
    final detailId = shift?.detalleId;
    if (!isDriver || shift?.estadoTurnoPersonal != 'En Curso' || detailId == null) return;
    final access = await LocationAccess.check(request: false);
    if (mounted && _shift == shift && access == LocationAccess.granted) {
      await DriverLocationService.startTracking(detailId);
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final currentUserName = SessionStorage.userName ?? (isDriver ? 'Conductor' : 'Trabajador');
      final isMarked = SessionStorage.isAttendanceMarkedToday;
      final markedTime = SessionStorage.attendanceMarkedTime;

      final shiftFuture = WorkerService.getShiftToday().catchError((_) => ShiftAssignment(
            hasSchedule: true,
            fecha: DateTime.now().toIso8601String().split('T').first,
            turno: 'Turno Actual',
            horarioTurno: 'Programado',
            estadoCamion: 'Operativo',
            rolEnTurno: SessionStorage.isDriver ? 'Conductor' : 'Ayudante',
            isDriver: SessionStorage.isDriver,
            estadoTurnoPersonal: WorkerService.shiftStatusNotifier.value,
            puedeIniciarTurno: true,
            entradaMarcada: isMarked,
            asistenciaEntradaHora: markedTime,
            vehiculo: {'codigo': 'Unidad Asignada', 'placa': 'En servicio'},
            conductor: {'nombre': currentUserName, 'es_el_usuario': true},
            ayudantes: const [],
            zona: null,
          ));
      final attendanceFuture = WorkerService.getAttendanceToday().catchError((_) => AttendanceStatus(
            fecha: '',
            horaActual: '',
            contractActive: true,
            contractMessage: '',
            registrosCount: isMarked ? 1 : 0,
            nextType: isMarked ? 'Salida' : 'Entrada',
            jornadaStatus: isMarked ? 'Activa' : 'Pendiente',
            turnoSugerido: '',
            registrosHoy: isMarked
                ? [
                    AttendanceRecord(
                      id: 1,
                      hora: markedTime ?? 'Registrada',
                      hora24h: markedTime ?? 'Registrada',
                      tipo: 'Entrada',
                      turno: 'Turno Actual',
                      estado: 'A tiempo',
                    ),
                  ]
                : [],
          ));
      final historyFuture = WorkerService.getAttendanceHistory().catchError((_) => <AttendanceHistoryItem>[]);
      final schedulesFuture = WorkerService.getWorkerSchedules().catchError((_) => <Map<String, dynamic>>[]);

      final results = await Future.wait([
        shiftFuture,
        attendanceFuture,
        historyFuture,
        schedulesFuture,
      ]);

      final shift = results[0] as ShiftAssignment;
      final attendance = results[1] as AttendanceStatus;
      final history = results[2] as List<AttendanceHistoryItem>;
      final schedules = results[3] as List<Map<String, dynamic>>;

      if (mounted) {
        setState(() {
          _shift = shift;
          _attendance = attendance;
          _history = history;
          _allSchedules = schedules;

          if (shift.ayudantes.isNotEmpty) {
            _crewMembers = shift.ayudantes.map((a) {
              return {
                'id': a['id'],
                'nombre': a['nombre']?.toString() ?? 'Ayudante',
                'rol': a['rol']?.toString() ?? 'Ayudante',
                'asistencia': a['asistencia_marcada'] == true,
                'hora': a['asistencia_hora']?.toString(),
              };
            }).toList();
          } else {
            _crewMembers = [];
          }
        });
      }

      WorkerService.shiftStatusNotifier.value = shift.estadoTurnoPersonal;
      WorkerService.crewAttendanceReadyNotifier.value = _isCrewAttendanceComplete;

      // Si el conductor tiene el turno en curso, verificar si el GPS está activo; si ya finalizó, detenerlo
      if (isDriver && shift.estadoTurnoPersonal == 'En Curso' && shift.detalleId != null) {
        if (!DriverLocationService.isTransmitting) {
          DriverLocationService.startTracking(shift.detalleId!);
        }
      } else if (DriverLocationService.isTransmitting) {
        DriverLocationService.stopTracking();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo cargar la programación del día.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleStartShift() async {
    if (!isDriver) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '⚠️ Solo el conductor asignado puede iniciar el recorrido.',
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (!_isConductorAttendanceMarked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '⚠️ Debes registrar tu asistencia de Entrada antes de iniciar el recorrido.',
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
      return;
    }

    if (_shift != null && !_shift!.estaEnVentanaDeInicio) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _shift!.mensajeHorarioInicio ??
                '⏳ El turno ${_shift!.turno} (${_shift!.horarioTurno}) solo puede iniciarse desde 15 minutos antes de su hora programada.',
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
      return;
    }

    // Si faltan ayudantes por marcar asistencia, confirmar con el conductor
    if (!_isCrewAttendanceComplete && _crewMembers.isNotEmpty) {
      final faltantes = _crewMembers
          .where((m) => m['asistencia'] != true)
          .map((m) => m['nombre']?.toString() ?? 'Ayudante')
          .join(', ');

      final bool? confirmar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cuadrilla Incompleta',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Text(
            'Los siguientes ayudantes aún no registran su asistencia de entrada:\n\n• $faltantes\n\n¿Deseas iniciar el recorrido de todas formas? Se incorporarán automáticamente al registrar su entrada.',
            style: GoogleFonts.poppins(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Cancelar', style: GoogleFonts.poppins(color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                'Sí, Iniciar',
                style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );

      if (confirmar != true) return;
    }

    setState(() {
      _isActionLoading = true;
    });

    try {
      final access = await LocationAccess.check();
      if (!mounted) return;
      Position? position;
      if (access == LocationAccess.granted) {
        try {
          position = await Geolocator.getCurrentPosition(
            locationSettings: LocationAccess.positionSettings,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      final resp = await WorkerService.startShift(lat: position?.latitude, lng: position?.longitude);
      final esConductor = resp['es_conductor'] as bool? ?? isDriver;
      final detalleId = (resp['programacion_detalle_id'] as int?) ?? _shift?.detalleId;

      if (esConductor && detalleId != null && access == LocationAccess.granted) {
        await DriverLocationService.startTracking(detalleId);
      }

      if (!mounted) return;
      final message = resp['message']?.toString() ?? 'Recorrido iniciado exitosamente.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            esConductor && access != LocationAccess.granted ? '$message ${access.message}' : message,
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      await _loadData();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message, style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isActionLoading = false;
        });
      }
    }
  }

  Future<void> _handleFinishShift() async {
    if (!isDriver) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '⚠️ Solo el conductor asignado puede finalizar el recorrido.',
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.flag_rounded, color: Color(0xFF15803D), size: 26),
            const SizedBox(width: 8),
            Text(
              'Finalizar Recorrido',
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        content: Text(
          '¿Estás seguro de que deseas finalizar el recorrido del turno de hoy?\n\nSe registrará la hora de cierre y el estado de la programación pasará a Finalizado.',
          style: GoogleFonts.poppins(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: GoogleFonts.poppins(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF15803D),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              'Sí, Finalizar',
              style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await WorkerService.finishShift();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Recorrido finalizado exitosamente.', style: GoogleFonts.poppins(color: Colors.white)),
              backgroundColor: AppColors.primary,
            ),
          );
          await _loadData();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al finalizar recorrido: $e', style: GoogleFonts.poppins(color: Colors.white)),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _handleMarkAttendance() async {
    setState(() {
      _isMarkingAttendance = true;
    });

    try {
      final now = DateTime.now();
      final horaStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      await SessionStorage.setAttendanceMarkedToday(true, hora: horaStr);

      try {
        await WorkerService.markAttendance();
      } catch (e) {
        debugPrint('Aviso sincronización backend asistencia: $e');
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Marcación de asistencia registrada exitosamente a las $horaStr.',
            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500),
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      await _loadData();
    } finally {
      if (mounted) {
        setState(() {
          _isMarkingAttendance = false;
        });
      }
    }
  }

  String _formatShiftDate(String? fechaIso) {
    if (fechaIso == null || fechaIso.isEmpty) {
      final now = DateTime.now();
      const dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
      const meses = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
      return '${dias[now.weekday - 1]} ${now.day.toString().padLeft(2, '0')} ${meses[now.month - 1]}';
    }
    try {
      final dt = DateTime.parse(fechaIso);
      const dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
      const meses = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
      return '${dias[dt.weekday - 1]} ${dt.day.toString().padLeft(2, '0')} ${meses[dt.month - 1]}';
    } catch (_) {
      return fechaIso;
    }
  }

  int _calculateStreetsCount(ShiftAssignment shift) {
    if (shift.zona == null || shift.zona!.rutas.isEmpty) return 0;
    int count = 0;
    for (final r in shift.zona!.rutas) {
      count += r.puntos.length;
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 54, color: AppColors.error),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.titleMedium.copyWith(color: AppColors.textPrimary),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final shift = _shift;
    final hasSchedule = shift != null && shift.hasSchedule;

    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        children: [
          // 1. Banner GPS En Vivo si es conductor transmitiendo
          if (shift != null && shift.isDriver) ...[
            ValueListenableBuilder<bool>(
              valueListenable: DriverLocationService.transmittingNotifier,
              builder: (context, isTransmitting, _) {
                if (!isTransmitting) {
                  final detailId = shift.detalleId;
                  if (shift.estadoTurnoPersonal != 'En Curso' || detailId == null) {
                    return const SizedBox.shrink();
                  }
                  return ListTile(
                    leading: const Icon(Icons.gps_off_rounded),
                    title: const Text('GPS desactivado'),
                    subtitle: const Text('Permite la ubicación para compartir el recorrido.'),
                    trailing: TextButton(
                      onPressed: () async {
                        final access = await LocationAccess.check();
                        if (!context.mounted || _shift != shift) return;
                        if (access == LocationAccess.granted) {
                          await DriverLocationService.startTracking(detailId);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(access.message)),
                          );
                        }
                      },
                      child: const Text('Activar'),
                    ),
                  );
                }
                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.gps_fixed_rounded, color: Color(0xFF166534), size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GPS ACTIVO Y EN VIVO',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF166534),
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Transmitiendo la ubicación del camión en tiempo real a los ciudadanos.',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: const Color(0xFF166534),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],

          // 2. Tarjeta Dinámica de Asistencia (Con acceso al historial de Entradas y Salidas)
          _buildAttendanceDynamicCard(shift),

          const SizedBox(height: 14),

          // 3. Tarjeta Principal Verde del Turno
          if (hasSchedule)
            _buildMainShiftCard(shift)
          else
            _buildNoScheduleCard(shift),

          const SizedBox(height: 14),

          // 4. Recursos Asignados (Camión y Cuadrilla)
          if (hasSchedule) _buildAssignedResourcesCard(shift),

          if (hasSchedule) const SizedBox(height: 14),

          // 5. Progreso Semanal de Turnos
          _buildWeeklyProgressCard(),

          const SizedBox(height: 14),

          // 6. Programación de Turnos (shifts.map como en Figma App.tsx)
          _buildSchedulesListSection(shift),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  /// Tarjeta Dinámica de Asistencia con enlace a Historial Completo
  Widget _buildAttendanceDynamicCard(ShiftAssignment? shift) {
    // Si NO se ha marcado entrada para este turno/día, la acción requerida es siempre 'Entrada'
    final entradaMarcada = _isConductorAttendanceMarked;
    final nextType = !entradaMarcada ? 'Entrada' : (_attendance?.nextType ?? 'Salida');
    final isEntrada = nextType == 'Entrada';
    final isCompleted = _attendance?.nextType == 'Completado' || _attendance?.jornadaStatus == 'Completado';

    String statusTitle = 'Control de Asistencia';
    String statusSubtitle;
    Color iconColor;
    IconData statusIcon;

    if (!entradaMarcada) {
      statusSubtitle = 'Entrada pendiente · Requerido para iniciar turno';
      iconColor = AppColors.primaryDark;
      statusIcon = Icons.fingerprint_rounded;
    } else if (!isCompleted) {
      final hora = shift?.asistenciaEntradaHora ??
          SessionStorage.attendanceMarkedTime ??
          (_attendance?.registrosHoy.isNotEmpty == true ? _attendance!.registrosHoy.first.hora : 'Registrada');
      statusSubtitle = 'Entrada registrada a las $hora · Jornada activa';
      iconColor = AppColors.primary;
      statusIcon = Icons.how_to_reg_rounded;
    } else {
      statusSubtitle = 'Jornada completa · Entrada y Salida registradas';
      iconColor = const Color(0xFF16A34A);
      statusIcon = Icons.check_circle_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1.2),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(statusIcon, color: iconColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusTitle,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      statusSubtitle,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: !entradaMarcada ? AppColors.textSecondary : AppColors.primaryDark,
                        fontWeight: !entradaMarcada ? FontWeight.w500 : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_isMarkingAttendance)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                )
              else if (!isCompleted)
                ElevatedButton(
                  onPressed: _handleMarkAttendance,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isEntrada ? AppColors.primary : AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 0,
                  ),
                  child: Text(
                    'Marcar $nextType',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, size: 16, color: Color(0xFF166534)),
                ),
            ],
          ),
          const Divider(height: 18, color: AppColors.border),
          // Enlace directo a la pantalla completa de Entradas y Salidas
          InkWell(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WorkerAttendanceScreen()),
              ).then((_) => _loadData());
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.list_alt_rounded, size: 15, color: AppColors.primaryDark),
                  const SizedBox(width: 6),
                  Text(
                    'Ver todas mis Entradas y Salidas →',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tarjeta Principal Verde del Turno (Paleta Verde y Ámbar)
  Widget _buildMainShiftCard(ShiftAssignment shift) {
    final estadoPersonal = shift.estadoTurnoPersonal;
    final conductorMarcado = _isConductorAttendanceMarked;
    final cuadrillaCompleta = _isCrewAttendanceComplete;
    final enVentanaHorario = shift.estaEnVentanaDeInicio;
    final puedeIniciar = isDriver && conductorMarcado && enVentanaHorario;
    final isCancelado = shift.estadoCamion == 'Cancelado';

    String badgeText;
    if (isCancelado) {
      badgeText = 'Programación cancelada';
    } else if (estadoPersonal == 'En Curso') {
      badgeText = 'Recorrido en curso';
    } else if (estadoPersonal == 'Finalizado') {
      badgeText = 'Recorrido finalizado';
    } else {
      if (!enVentanaHorario) {
        badgeText = 'Programado (Aún fuera de horario)';
      } else if (!isDriver) {
        badgeText = 'Esperando al conductor';
      } else if (!conductorMarcado) {
        badgeText = 'Entrada pendiente';
      } else if (!cuadrillaCompleta) {
        badgeText = 'Listo (Cuadrilla incompleta)';
      } else {
        badgeText = 'Listo para iniciar';
      }
    }

    String horaInicio = shift.horaInicioPersonal ?? '';
    String horaFin = shift.horaFinPersonal ?? '';
    if (horaInicio.isEmpty || horaFin.isEmpty) {
      if (shift.horarioTurno.contains('-')) {
        final parts = shift.horarioTurno.split('-');
        if (horaInicio.isEmpty) horaInicio = parts[0].trim();
        if (horaFin.isEmpty) horaFin = parts[1].trim();
      } else {
        if (horaInicio.isEmpty) horaInicio = '06:45';
        if (horaFin.isEmpty) horaFin = '09:30';
      }
    }

    final totalCalles = _calculateStreetsCount(shift);

    String explanatoryMsg;
    if (isCancelado) {
      explanatoryMsg = 'Esta programación fue cancelada por la administración. Consulta con el área de operaciones o revisa tu calendario de turnos.';
    } else if (estadoPersonal == 'Pendiente') {
      if (!enVentanaHorario) {
        explanatoryMsg = shift.mensajeHorarioInicio ??
            'El turno ${shift.turno} inicia a las $horaInicio. Solo se permite iniciar el recorrido desde 15 minutos antes de la hora programada.';
      } else if (!isDriver) {
        explanatoryMsg = 'Solo el conductor asignado a la unidad puede iniciar el recorrido una vez que toda la cuadrilla haya marcado asistencia.';
      } else if (!conductorMarcado) {
        explanatoryMsg = 'Debes registrar tu asistencia de entrada en el control superior para habilitar el inicio del recorrido.';
      } else if (!cuadrillaCompleta) {
        explanatoryMsg = 'Tu asistencia de entrada está lista. Hay ayudantes pendientes de marcar, pero puedes iniciar el recorrido si es necesario.';
      } else {
        explanatoryMsg = 'Toda la cuadrilla está presente. Presiona el botón para iniciar el recorrido y comenzar la transmisión GPS en vivo.';
      }
    } else if (estadoPersonal == 'En Curso') {
      explanatoryMsg = 'Iniciado a las $horaInicio · Camión dentro de la zona transmitiendo ubicación GPS.';
    } else {
      explanatoryMsg = 'Turno y recorrido finalizados y registrados exitosamente.';
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isCancelado
              ? [const Color(0xFF7F1D1D), const Color(0xFF991B1B)]
              : [AppColors.primaryDark, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (isCancelado ? const Color(0xFF7F1D1D) : AppColors.primaryDark).withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Badge Estado Turno
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isCancelado ? const Color(0xFFFEE2E2) : AppColors.accent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              badgeText,
              style: GoogleFonts.poppins(
                color: isCancelado ? const Color(0xFFDC2626) : AppColors.accentText,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Nombre de Zona / Sector
          Text(
            shift.zona?.nombre ?? 'Zona Norte',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),

          // Fecha
          Text(
            _formatShiftDate(shift.fecha),
            style: GoogleFonts.poppins(
              color: AppColors.onPrimaryMuted,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),

          // 3 Columnas Métricas (Inicio / Fin / Calles)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Inicio', style: GoogleFonts.poppins(color: AppColors.onPrimaryMuted, fontSize: 11)),
                    const SizedBox(height: 2),
                    Text(
                      horaInicio,
                      style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              Container(height: 28, width: 1, color: Colors.white24),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 14.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Fin', style: GoogleFonts.poppins(color: AppColors.onPrimaryMuted, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text(
                        horaFin,
                        style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              Container(height: 28, width: 1, color: Colors.white24),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 14.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Calles', style: GoogleFonts.poppins(color: AppColors.onPrimaryMuted, fontSize: 11)),
                      const SizedBox(height: 2),
                      Text(
                        '$totalCalles',
                        style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Línea divisoria sutil
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 12),

          // Mensaje explicativo
          Text(
            explanatoryMsg,
            style: GoogleFonts.poppins(
              color: AppColors.onPrimaryMuted,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),

          // Botón de Acción Principal en Ámbar (App.tsx)
          if (isCancelado) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF7F1D1D).withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF87171).withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cancel_outlined, size: 20, color: Color(0xFFFECACA)),
                  const SizedBox(width: 8),
                  Text(
                    'Programación Cancelada',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFECACA),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (estadoPersonal == 'Pendiente') ...[
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: (puedeIniciar && !_isActionLoading) ? _handleStartShift : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: puedeIniciar ? AppColors.accent : AppColors.primaryDarkest,
                  foregroundColor: puedeIniciar ? AppColors.accentText : AppColors.onPrimaryMuted.withValues(alpha: 0.5),
                  elevation: puedeIniciar ? 2 : 0,
                  disabledBackgroundColor: AppColors.primaryDarkest,
                  disabledForegroundColor: AppColors.onPrimaryMuted.withValues(alpha: 0.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isActionLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            (!isDriver || !enVentanaHorario)
                                ? Icons.lock_clock_rounded
                                : Icons.play_arrow_rounded,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            !enVentanaHorario
                                ? 'Habilitado 15 min antes ($horaInicio)'
                                : !isDriver
                                    ? 'Esperando al Conductor'
                                    : !conductorMarcado
                                        ? 'Marca tu asistencia primero'
                                        : !cuadrillaCompleta
                                            ? 'Iniciar (Cuadrilla incompleta)'
                                            : 'Iniciar recorrido',
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ] else if (estadoPersonal == 'En Curso') ...[
            if (isDriver)
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: _isActionLoading ? null : _handleFinishShift,
                  icon: const Icon(Icons.stop_circle_outlined, size: 20),
                  label: _isActionLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(
                          'Finalizar recorrido',
                          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.local_shipping_rounded, color: AppColors.accent, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Recorrido en curso · Conduce ${shift.conductor?['nombre'] ?? 'el conductor asignado'}',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_rounded, color: AppColors.accent, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Turno finalizado y registrado',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Tarjeta de Sin Programación
  Widget _buildNoScheduleCard(ShiftAssignment? shift) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        children: [
          const Icon(Icons.calendar_today_outlined, size: 54, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'Sin turno asignado para hoy',
            style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            shift?.message ?? 'No estás asignado a ninguna cuadrilla en la fecha actual.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Actualizar'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }

  /// Recursos Asignados (Camión y Cuadrilla con control de asistencia)
  Widget _buildAssignedResourcesCard(ShiftAssignment shift) {
    final v = shift.vehiculo;
    final truckText = v != null
        ? '${v['codigo'] ?? 'Unidad'} · Placa ${v['placa'] ?? 'S/P'}'
        : 'Unidad asignada al turno';

    final conductorNombre = shift.conductor?['nombre']?.toString() ??
        (isDriver ? (SessionStorage.userName ?? 'Tú (Conductor)') : 'Conductor asignado');
    final conductorPresente = isDriver ? _isConductorAttendanceMarked : true;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Camión asignado
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.local_shipping_outlined, color: AppColors.primaryDark, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Camión asignado',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      truckText,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Operativo',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF166534),
                  ),
                ),
              ),
            ],
          ),

          const Divider(height: 22, color: AppColors.border),

          // 2. Encabezado de Cuadrilla
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.people_outline_rounded, color: AppColors.primaryDark, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cuadrilla asignada',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Control de asistencia del equipo de trabajo',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Fila del Conductor
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            margin: const EdgeInsets.only(bottom: 6),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.secondaryBorder.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                const Icon(Icons.airline_seat_recline_normal_rounded, size: 18, color: AppColors.primaryDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        conductorNombre,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Conductor asignado',
                        style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: conductorPresente ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    conductorPresente ? '✓ Presente' : '⏳ Pendiente',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: conductorPresente ? const Color(0xFF166534) : const Color(0xFFD97706),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filas de Ayudantes (Producción: Estado real de asistencia)
          ..._crewMembers.map((m) {
            final isPresent = m['asistencia'] == true;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isPresent
                      ? AppColors.secondaryBorder.withValues(alpha: 0.6)
                      : const Color(0xFFFDE68A),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.person_outline_rounded,
                    size: 18,
                    color: isPresent ? AppColors.primary : const Color(0xFFD97706),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m['nombre']?.toString() ?? 'Ayudante',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          m['rol']?.toString() ?? 'Ayudante',
                          style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isPresent ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      isPresent
                          ? (m['hora'] != null && m['hora'].toString().isNotEmpty
                              ? '✓ Presente (${m['hora']})'
                              : '✓ Presente')
                          : '⏳ Pendiente',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isPresent ? const Color(0xFF166534) : const Color(0xFFD97706),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Progreso Semanal de Turnos
  Widget _buildWeeklyProgressCard() {
    final activeSchedules = _allSchedules.where((s) => (s['estado_camion']?.toString() ?? '') != 'Cancelado').toList();
    final int completedFromSchedules = activeSchedules
        .where((s) => (s['estado_camion']?.toString() ?? '') == 'Finalizado')
        .length;
    final int turnosCompletados = completedFromSchedules > 0
        ? completedFromSchedules
        : _history.where((h) => h.tipo.toLowerCase().contains('entrada')).length;
    final int turnosTotales = activeSchedules.isNotEmpty
        ? (activeSchedules.length > 5 ? 5 : activeSchedules.length)
        : (turnosCompletados > 5 ? turnosCompletados : 5);
    final double progress = turnosTotales > 0 ? (turnosCompletados / turnosTotales).clamp(0.0, 1.0) : 0.0;
    final int pendientes = (turnosTotales - turnosCompletados).clamp(0, turnosTotales);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Turnos esta semana',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                '$turnosCompletados/$turnosTotales',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.secondaryLight,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$pendientes turno(s) pendiente(s)',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// Programación de Turnos
  Widget _buildSchedulesListSection(ShiftAssignment? currentShift) {
    final List<Map<String, dynamic>> list = [];
    if (_allSchedules.isNotEmpty) {
      for (final s in _allSchedules.take(5)) {
        final zona = s['zona'] as Map<String, dynamic>?;
        final horario = s['horario_turno']?.toString() ?? '';
        String start = '06:45';
        String end = '14:00';
        if (horario.contains('-')) {
          final parts = horario.split('-');
          start = parts[0].trim();
          end = parts[1].trim();
        }
        final estado = s['estado_camion']?.toString() ?? 'Programado';
        list.add({
          'date': _formatShiftDate(s['fecha']?.toString()),
          'zone': zona?['nombre']?.toString() ?? 'Sector asignado',
          'streets': (currentShift != null && currentShift.detalleId == s['programacion_detalle_id'])
              ? _calculateStreetsCount(currentShift)
              : 6,
          'start': start,
          'end': end,
          'status': estado == 'Finalizado' ? 'done' : 'pending',
        });
      }
    } else if (currentShift != null && currentShift.hasSchedule) {
      list.add({
        'date': _formatShiftDate(currentShift.fecha),
        'zone': currentShift.zona?.nombre ?? 'Sector asignado',
        'streets': _calculateStreetsCount(currentShift),
        'start': currentShift.horaInicioPersonal ??
            (currentShift.horarioTurno.contains('-') ? currentShift.horarioTurno.split('-')[0].trim() : '06:45'),
        'end': currentShift.horaFinPersonal ??
            (currentShift.horarioTurno.contains('-') ? currentShift.horarioTurno.split('-')[1].trim() : '09:30'),
        'status': currentShift.estadoTurnoPersonal == 'Finalizado' ? 'done' : 'pending',
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'PROGRAMACIÓN DE TURNOS',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
                letterSpacing: 0.6,
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => WorkerSchedulesScreen(currentShift: currentShift)),
                );
              },
              child: Text(
                'Ver todas →',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (list.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Text(
                'No hay turnos programados registrados.',
                style: GoogleFonts.poppins(color: AppColors.textSecondary, fontSize: 12.5),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
              boxShadow: AppStyles.cardShadow,
            ),
            child: Column(
              children: list.map((s) {
                final isDone = s['status'] == 'done';
                final isLast = list.last == s;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s['date'] as String,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${s['zone']}${s['streets'] != null && (s['streets'] as int) > 0 ? ' · ${s['streets']} calles' : ''}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                '${s['start']}',
                                style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4.0),
                                child: Text('→', style: TextStyle(color: AppColors.onPrimaryMuted)),
                              ),
                              Text(
                                '${s['end']}',
                                style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: isDone ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isDone ? Icons.check : Icons.access_time_rounded,
                              size: 14,
                              color: isDone ? const Color(0xFF166534) : const Color(0xFFD97706),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isLast) const Divider(height: 1, color: AppColors.border),
                  ],
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}
