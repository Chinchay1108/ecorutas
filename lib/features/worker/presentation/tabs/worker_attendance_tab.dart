import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/attendance_model.dart';
import '../../../../data/services/worker_service.dart';

class WorkerAttendanceTab extends StatefulWidget {
  const WorkerAttendanceTab({super.key});

  @override
  State<WorkerAttendanceTab> createState() => _WorkerAttendanceTabState();
}

class _WorkerAttendanceTabState extends State<WorkerAttendanceTab> {
  static const List<String> _diasSemana = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  static const List<String> _meses = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  String _formatFechaEspanol(DateTime dt) {
    final dia = _diasSemana[dt.weekday - 1];
    final mes = _meses[dt.month - 1];
    return '$dia ${dt.day} de $mes';
  }

  String _formatHora(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final second = dt.second.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${hour.toString().padLeft(2, '0')}:$minute:$second $period';
  }

  AttendanceStatus? _status;
  bool _isLoading = true;
  bool _isMarking = false;
  String? _errorMessage;

  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _startClock();
    _loadData();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  void _startClock() {
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _now = DateTime.now();
        });
      }
    });
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final status = await WorkerService.getAttendanceToday();

      if (mounted) {
        setState(() {
          _status = status;
        });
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
          _errorMessage = 'No se pudo cargar la asistencia.';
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

  Future<void> _handleMarkAttendance() async {
    setState(() {
      _isMarking = true;
    });

    try {
      final resp = await WorkerService.markAttendance();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resp['message']?.toString() ?? 'Marcación exitosa'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadData();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isMarking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = _formatHora(_now);
    final dateStr = _formatFechaEspanol(_now);

    return Scaffold(
      backgroundColor: AppTheme.fondo,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.principal))
          : RefreshIndicator(
              color: AppTheme.principal,
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  // Reloj en tiempo real
                  Card(
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: AppTheme.cardBorder, width: 1.2),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                      child: Column(
                        children: [
                          Text(
                            dateStr.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.principal,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            timeStr,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.titulos,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _status?.contractActive == true ? Icons.check_circle : Icons.warning_amber,
                                size: 16,
                                color: _status?.contractActive == true ? Colors.green : Colors.red,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _status?.contractMessage ?? 'Comprobando contrato...',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _status?.contractActive == true ? Colors.green.shade800 : Colors.red.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade800)),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Botón de Marcación y Estado del Ciclo
                  if (_status?.nextType == 'Entrada') ...[
                    if ((_status?.registrosHoy ?? []).any((r) => r.tipo == 'Entrada')) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppTheme.secundario.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.secundario),
                        ),
                        child: Row(
                          children: const [
                            Icon(Icons.pause_circle_outline, color: AppTheme.titulos, size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Fuera de jornada / En pausa (Almuerzo o refrigerio). Marca tu reingreso al retomar labores.',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.titulos),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    FilledButton.icon(
                      onPressed: (_isMarking || _status?.contractActive != true) ? null : _handleMarkAttendance,
                      icon: const Icon(Icons.login, size: 26),
                      label: Text(
                        _isMarking
                            ? 'Registrando...'
                            : (!(_status?.registrosHoy ?? []).any((r) => r.tipo == 'Entrada')
                                ? 'Marcar Entrada de Asistencia'
                                : 'Marcar Reingreso / Entrada'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.principal,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ] else if (_status?.nextType == 'Salida') ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: (_status?.registrosCount ?? 0) == 0 ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (_status?.registrosCount ?? 0) == 0 ? const Color(0xFFFDE68A) : const Color(0xFF86EFAC),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            (_status?.registrosCount ?? 0) == 0 ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                            color: (_status?.registrosCount ?? 0) == 0 ? const Color(0xFF92400E) : const Color(0xFF166534),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              (_status?.registrosCount ?? 0) == 0 && (_status?.estadoMensaje.isNotEmpty ?? false)
                                  ? _status!.estadoMensaje
                                  : 'En servicio activo. Marca salida para refrigerio, almuerzo o fin de turno.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: (_status?.registrosCount ?? 0) == 0 ? const Color(0xFF92400E) : const Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: (_isMarking || _status?.contractActive != true) ? null : _handleMarkAttendance,
                      icon: const Icon(Icons.logout, size: 26),
                      label: Text(
                        _isMarking ? 'Registrando...' : 'Marcar Salida de Asistencia',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.secundario,
                        foregroundColor: AppTheme.titulos,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Marcaciones del Turno Actual
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Marcaciones del turno',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.titulos),
                      ),
                      if (_status?.turnoSugerido.isNotEmpty ?? false)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.principal.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.principal.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            'Turno ${_status!.turnoSugerido}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.principal,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (_status?.registrosHoy.isEmpty ?? true)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: const Center(
                          child: Text(
                            'Aún no has registrado marcaciones en este turno.',
                            style: TextStyle(color: AppTheme.subtitulos),
                          ),
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Column(
                        children: _status!.registrosHoy.map((reg) {
                          final isEntrada = reg.tipo == 'Entrada';
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isEntrada ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
                              child: Icon(
                                isEntrada ? Icons.login : Icons.logout,
                                color: isEntrada ? const Color(0xFF166534) : const Color(0xFF92400E),
                              ),
                            ),
                            title: Text(
                              '${reg.tipo} — ${reg.hora}',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.titulos),
                            ),
                            subtitle: Text('Turno: ${reg.turno}', style: const TextStyle(color: AppTheme.subtitulos)),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.green.shade200),
                              ),
                              child: Text(
                                reg.estado,
                                style: TextStyle(color: Colors.green.shade800, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
