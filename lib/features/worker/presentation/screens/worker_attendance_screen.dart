import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../data/models/attendance_model.dart';
import '../../../../data/services/worker_service.dart';

class WorkerAttendanceScreen extends StatefulWidget {
  const WorkerAttendanceScreen({super.key});

  @override
  State<WorkerAttendanceScreen> createState() => _WorkerAttendanceScreenState();
}

class _WorkerAttendanceScreenState extends State<WorkerAttendanceScreen> {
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
  List<AttendanceHistoryItem> _history = [];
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
      final statusFuture = WorkerService.getAttendanceToday();
      final historyFuture = WorkerService.getAttendanceHistory().catchError((_) => <AttendanceHistoryItem>[]);

      final results = await Future.wait([statusFuture, historyFuture]);

      if (mounted) {
        setState(() {
          _status = results[0] as AttendanceStatus;
          _history = results[1] as List<AttendanceHistoryItem>;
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
          content: Text(
            resp['message']?.toString() ?? 'Marcación exitosa',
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
      backgroundColor: AppColors.background,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Cabecera institucional
            Container(
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top + 10,
                bottom: 14,
                left: 16,
                right: 16,
              ),
              decoration: const BoxDecoration(
                color: AppColors.primaryDark,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Control de Asistencia',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.white),
                    onPressed: _loadData,
                  ),
                ],
              ),
            ),

            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primary),
                    )
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: _loadData,
                      child: ListView(
                        padding: const EdgeInsets.all(16.0),
                        children: [
                          // 1. Reloj en tiempo real
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border, width: 1.2),
                              boxShadow: AppStyles.cardShadow,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  dateStr.toUpperCase(),
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  timeStr,
                                  style: GoogleFonts.poppins(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _status?.contractActive == true ? Icons.check_circle : Icons.warning_amber,
                                      size: 16,
                                      color: _status?.contractActive == true ? AppColors.primary : AppColors.error,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _status?.contractMessage ?? 'Comprobando contrato...',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: _status?.contractActive == true ? AppColors.primaryDark : AppColors.error,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.errorLight,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.errorBorder),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: GoogleFonts.poppins(color: AppColors.error, fontSize: 13),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // 2. Botón de Marcación y Estado del Ciclo (Entrada / Salida)
                          _buildMarkButtonSection(),

                          const SizedBox(height: 20),

                          // 3. Marcaciones del turno de hoy
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'MARCACIONES DE HOY',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textSecondary,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              if (_status?.turnoSugerido.isNotEmpty ?? false)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondaryLight,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Text(
                                    'Turno ${_status!.turnoSugerido}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),

                          if (_status?.registrosHoy.isEmpty ?? true)
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Center(
                                child: Text(
                                  'Aún no has registrado marcaciones en el turno de hoy.',
                                  style: GoogleFonts.poppins(color: AppColors.textSecondary, fontSize: 13),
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
                                children: _status!.registrosHoy.map((reg) {
                                  final isEntrada = reg.tipo.toLowerCase().contains('entrada');
                                  return ListTile(
                                    leading: Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: isEntrada ? const Color(0xFFDCFCE7) : AppColors.secondaryLight,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        isEntrada ? Icons.login : Icons.logout,
                                        color: isEntrada ? const Color(0xFF166534) : const Color(0xFF92400E),
                                        size: 20,
                                      ),
                                    ),
                                    title: Text(
                                      '${reg.tipo} — ${reg.hora}',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'Turno: ${reg.turno}',
                                      style: GoogleFonts.poppins(color: AppColors.textSecondary, fontSize: 12),
                                    ),
                                    trailing: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFF86EFAC)),
                                      ),
                                      child: Text(
                                        reg.estado,
                                        style: GoogleFonts.poppins(
                                          color: const Color(0xFF166534),
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),

                          const SizedBox(height: 24),

                          // 4. Historial anterior de Entradas y Salidas
                          Text(
                            'HISTORIAL ANTERIOR DE ASISTENCIA',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textSecondary,
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 10),

                          if (_history.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Center(
                                child: Text(
                                  'No hay registros históricos previos disponibles.',
                                  style: GoogleFonts.poppins(color: AppColors.textSecondary, fontSize: 13),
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
                                children: _history.take(15).map((h) {
                                  final isEntrada = h.tipo.toLowerCase().contains('entrada');
                                  return ListTile(
                                    dense: true,
                                    leading: Icon(
                                      isEntrada ? Icons.login : Icons.logout,
                                      color: isEntrada ? AppColors.primary : AppColors.amberDark,
                                      size: 18,
                                    ),
                                    title: Text(
                                      '${h.fecha} · ${h.hora}',
                                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                    subtitle: Text(
                                      '${h.tipo} · Turno ${h.turno}',
                                      style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textSecondary),
                                    ),
                                    trailing: Text(
                                      h.estado,
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMarkButtonSection() {
    final nextType = _status?.nextType ?? 'Entrada';
    final isEntrada = nextType == 'Entrada';
    final hasAlreadyEntered = (_status?.registrosHoy ?? []).any((r) => r.tipo.toLowerCase().contains('entrada'));

    if (nextType == 'Completado') {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFDCFCE7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF86EFAC)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF166534), size: 22),
            const SizedBox(width: 8),
            Text(
              'Jornada Completa Registrada',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF166534),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    String buttonLabel;
    if (isEntrada) {
      buttonLabel = !hasAlreadyEntered ? 'Marcar Entrada de Asistencia' : 'Marcar Reingreso / Entrada';
    } else {
      buttonLabel = 'Marcar Salida de Asistencia';
    }

    return Column(
      children: [
        if (!isEntrada)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.secondaryLight,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: AppColors.primaryDark, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Entrada ya registrada. Al culminar tus labores o salir a pausa, registra tu Salida.',
                    style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            onPressed: (_isMarking || _status?.contractActive != true) ? null : _handleMarkAttendance,
            icon: _isMarking
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Icon(isEntrada ? Icons.login : Icons.logout, size: 22),
            label: Text(
              _isMarking ? 'Registrando...' : buttonLabel,
              style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: isEntrada ? AppColors.primary : AppColors.primaryDark,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }
}
