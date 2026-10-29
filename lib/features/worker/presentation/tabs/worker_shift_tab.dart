import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/shift_model.dart';
import '../../../../data/services/driver_location_service.dart';
import '../../../../data/services/worker_service.dart';

class WorkerShiftTab extends StatefulWidget {
  final VoidCallback onNavigateToAttendance;

  const WorkerShiftTab({super.key, required this.onNavigateToAttendance});

  @override
  State<WorkerShiftTab> createState() => _WorkerShiftTabState();
}

class _WorkerShiftTabState extends State<WorkerShiftTab> {
  ShiftAssignment? _shift;
  bool _isLoading = true;
  String? _errorMessage;
  bool _isActionLoading = false;

  @override
  void initState() {
    super.initState();
    _loadShift();
  }

  Future<void> _loadShift() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final shift = await WorkerService.getShiftToday();
      setState(() {
        _shift = shift;
      });

      // Si el conductor tiene el turno en curso, verificar si el GPS esta activo
      if (shift.isDriver && shift.estadoTurnoPersonal == 'En Curso' && shift.detalleId != null) {
        if (!DriverLocationService.isTransmitting) {
          DriverLocationService.startTracking(shift.detalleId!);
        }
      }
    } on ApiException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'No se pudo cargar la programación del día.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleStartShift() async {
    setState(() {
      _isActionLoading = true;
    });

    try {
      final resp = await WorkerService.startShift();
      final esConductor = resp['es_conductor'] as bool? ?? false;

      if (esConductor && _shift?.detalleId != null) {
        await DriverLocationService.startTracking(_shift!.detalleId!);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resp['message']?.toString() ?? 'Turno iniciado.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadShift();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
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
    setState(() {
      _isActionLoading = true;
    });

    try {
      final resp = await WorkerService.finishShift();
      DriverLocationService.stopTracking();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resp['message']?.toString() ?? 'Turno finalizado.'),
          backgroundColor: Colors.blueGrey,
        ),
      );
      await _loadShift();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isActionLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 54, color: AppTheme.errorColor),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.titulos,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _loadShift,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.principal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Reintentar', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    if (_shift == null || !_shift!.hasSchedule) {
      return RefreshIndicator(
        onRefresh: _loadShift,
        color: AppTheme.principal,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 60),
            Icon(Icons.calendar_today_outlined, size: 72, color: AppTheme.principal.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            const Text(
              'Sin programación para hoy',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.titulos,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _shift?.message ?? 'No estás asignado a ninguna cuadrilla en la fecha actual.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.subtitulos, fontSize: 14),
            ),
            const SizedBox(height: 24),
            Center(
              child: FilledButton(
                onPressed: _loadShift,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.principal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Actualizar', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      );
    }

    final shift = _shift!;

    return RefreshIndicator(
      onRefresh: _loadShift,
      child: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Banner Conductor Transmitiendo GPS
          if (shift.isDriver) ...[
            ValueListenableBuilder<bool>(
              valueListenable: DriverLocationService.transmittingNotifier,
              builder: (context, isTransmitting, _) {
                if (!isTransmitting) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.gps_fixed, color: Color(0xFF166534)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'GPS ACTIVO Y EN VIVO',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF166534),
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Compartiendo ubicación del camión en tiempo real con los ciudadanos.',
                              style: TextStyle(fontSize: 12, color: Color(0xFF166534)),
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

          // Tarjeta Principal del Turno
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Color(int.parse(shift.colorTurno.replaceFirst('#', '0xFF'))).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Color(int.parse(shift.colorTurno.replaceFirst('#', '0xFF'))),
                          ),
                        ),
                        child: Text(
                          'TURNO ${shift.turno.toUpperCase()}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(int.parse(shift.colorTurno.replaceFirst('#', '0xFF'))),
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: shift.estadoTurnoPersonal == 'En Curso'
                              ? Colors.green.shade100
                              : shift.estadoTurnoPersonal == 'Finalizado'
                                  ? Colors.grey.shade200
                                  : Colors.amber.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          shift.estadoTurnoPersonal.toUpperCase(),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: shift.estadoTurnoPersonal == 'En Curso'
                                ? Colors.green.shade900
                                : shift.estadoTurnoPersonal == 'Finalizado'
                                    ? Colors.grey.shade800
                                    : Colors.amber.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    shift.horarioTurno.isNotEmpty ? shift.horarioTurno : 'Horario asignado',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.titulos,
                    ),
                  ),
                  const Divider(height: 24, color: AppTheme.cardBorder),

                  // Zona y Vehículo
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: AppTheme.principal),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          shift.zona != null ? 'Sector: ${shift.zona!.nombre}' : 'Zona no definida',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.titulos),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (shift.vehiculo != null) ...[
                    Row(
                      children: [
                        const Icon(Icons.local_shipping_outlined, color: AppTheme.subtitulos),
                        const SizedBox(width: 8),
                        Text(
                          'Camión: ${shift.vehiculo!['placa']} (${shift.vehiculo!['modelo'] ?? ''})',
                          style: const TextStyle(fontWeight: FontWeight.w600, color: AppTheme.titulos),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],

                  Row(
                    children: [
                      Icon(
                        shift.isDriver ? Icons.badge : Icons.handshake_outlined,
                        color: AppTheme.principal,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Tu rol hoy: ${shift.rolEnTurno}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.titulos),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Tarjeta de Asistencia previa requerida
          if (!shift.entradaMarcada) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.secundario.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.secundario),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: AppTheme.titulos),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Asistencia de Entrada requerida',
                          style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.titulos),
                        ),
                        Text(
                          'Debes registrar tu asistencia antes de poder marcar el inicio de turno.',
                          style: TextStyle(fontSize: 12, color: AppTheme.subtitulos),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onNavigateToAttendance,
                    child: const Text('Marcar', style: TextStyle(color: AppTheme.principal, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Botones de Inicio y Fin de Turno
          if (shift.estadoTurnoPersonal == 'Pendiente') ...[
            FilledButton.icon(
              onPressed: (!shift.entradaMarcada || _isActionLoading) ? null : _handleStartShift,
              icon: const Icon(Icons.play_arrow),
              label: Text(
                _isActionLoading ? 'Iniciando...' : 'Marcar Inicio de Turno',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.principal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ] else if (shift.estadoTurnoPersonal == 'En Curso') ...[
            FilledButton.icon(
              onPressed: _isActionLoading ? null : _handleFinishShift,
              icon: const Icon(Icons.stop),
              label: Text(
                _isActionLoading ? 'Finalizando...' : 'Marcar Finalización de Turno',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.errorColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.check_circle, color: AppTheme.principal),
                  SizedBox(width: 8),
                  Text(
                    'Has completado tu turno operativo de hoy.',
                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.titulos),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),

          // Cuadrilla del Turno
          Text('Cuadrilla asignada', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),

          Card(
            elevation: 1,
            child: Column(
              children: [
                if (shift.conductor != null)
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFDCFCE7),
                      child: Icon(Icons.drive_eta, color: Color(0xFF166534)),
                    ),
                    title: Text(shift.conductor!['nombre']?.toString() ?? 'Conductor'),
                    subtitle: Text('Conductor • DNI: ${shift.conductor!['dni'] ?? ''}'),
                    trailing: shift.conductor!['es_el_usuario'] == true
                        ? const Chip(label: Text('Tú'), visualDensity: VisualDensity.compact)
                        : null,
                  ),
                ...shift.ayudantes.map((a) {
                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE0F2FE),
                      child: Icon(Icons.person, color: Color(0xFF0369A1)),
                    ),
                    title: Text(a['nombre']?.toString() ?? 'Ayudante'),
                    subtitle: Text('Ayudante • DNI: ${a['dni'] ?? ''}'),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
