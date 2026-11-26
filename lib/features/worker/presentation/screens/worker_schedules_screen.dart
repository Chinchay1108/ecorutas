import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../data/models/shift_model.dart';
import '../../../../data/services/worker_service.dart';

class WorkerSchedulesScreen extends StatefulWidget {
  final ShiftAssignment? currentShift;

  const WorkerSchedulesScreen({super.key, this.currentShift});

  @override
  State<WorkerSchedulesScreen> createState() => _WorkerSchedulesScreenState();
}

class _WorkerSchedulesScreenState extends State<WorkerSchedulesScreen> {
  List<Map<String, dynamic>> _shifts = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  Future<void> _loadSchedules() async {
    setState(() => _isLoading = true);

    try {
      final items = await WorkerService.getWorkerSchedules();
      if (items.isNotEmpty && mounted) {
        setState(() {
          _shifts = items.map((s) {
            final zona = s['zona'] as Map<String, dynamic>?;
            final horario = s['horario_turno']?.toString() ?? '';
            String start = '—';
            String end = '—';
            if (horario.contains('-')) {
              final parts = horario.split('-');
              start = parts[0].trim();
              end = parts[1].trim();
            } else if (horario.isNotEmpty) {
              start = horario;
            }

            return {
              'date': s['fecha']?.toString() ?? 'Fecha no disp.',
              'zone': zona?['nombre']?.toString() ?? 'Zona no asignada',
              'turno': s['turno']?.toString() ?? '',
              'start': start,
              'end': end,
              'estado': s['estado_camion']?.toString() ?? 'Programado',
              'codigo': s['codigo']?.toString() ?? '',
            };
          }).toList();
          _isLoading = false;
        });
        return;
      }
    } catch (_) {}

    // Fallback: Si la API de listado no devuelve datos, usar currentShift si existe
    if (widget.currentShift != null && widget.currentShift!.hasSchedule && mounted) {
      final s = widget.currentShift!;
      setState(() {
        _shifts = [
          {
            'date': s.fecha.isNotEmpty ? s.fecha : 'Hoy',
            'zone': s.zona?.nombre ?? 'Sector asignado',
            'turno': s.turno,
            'start': s.horaInicioPersonal ?? (s.horarioTurno.contains('-') ? s.horarioTurno.split('-')[0].trim() : '06:45'),
            'end': s.horaFinPersonal ?? (s.horarioTurno.contains('-') ? s.horarioTurno.split('-')[1].trim() : '09:30'),
            'estado': s.estadoCamion.isNotEmpty ? s.estadoCamion : 'Programado',
            'codigo': '',
          }
        ];
        _isLoading = false;
      });
      return;
    }

    if (mounted) {
      setState(() {
        _shifts = [];
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
                      'Todas mis Programaciones',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                    onPressed: _loadSchedules,
                    tooltip: 'Actualizar',
                  ),
                ],
              ),
            ),

            // Tarjeta Informativa
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppStyles.cardShadow,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.event_note_rounded, color: AppColors.primaryDark, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Programación de Cuadrilla',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Sincronizado con el sistema web municipal',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Lista de turnos o estado vacío
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primary),
                    )
                  : _shifts.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.event_busy_rounded, size: 54, color: AppColors.textMuted),
                                const SizedBox(height: 14),
                                Text(
                                  'Sin turnos programados',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'No tienes turnos programados en el calendario actual.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadSchedules,
                          color: AppColors.primary,
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: _shifts.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final s = _shifts[index];
                              final estado = s['estado'] as String? ?? 'Programado';
                              final isCancelado = estado == 'Cancelado';
                              final isFinalizado = estado == 'Finalizado';
                              final isEnCurso = estado == 'En Curso';

                              Color badgeBg = const Color(0xFFFEF3C7);
                              Color badgeColor = const Color(0xFFD97706);
                              IconData iconStatus = Icons.access_time_rounded;

                              if (isCancelado) {
                                badgeBg = const Color(0xFFFEE2E2);
                                badgeColor = const Color(0xFFDC2626);
                                iconStatus = Icons.cancel_outlined;
                              } else if (isFinalizado) {
                                badgeBg = const Color(0xFFDCFCE7);
                                badgeColor = const Color(0xFF166534);
                                iconStatus = Icons.check_circle_outline_rounded;
                              } else if (isEnCurso) {
                                badgeBg = const Color(0xFFE0F2FE);
                                badgeColor = const Color(0xFF0284C7);
                                iconStatus = Icons.play_arrow_rounded;
                              }

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isCancelado ? const Color(0xFFFCA5A5) : AppColors.border,
                                  ),
                                  boxShadow: AppStyles.cardShadow,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                s['date'] as String,
                                                style: GoogleFonts.poppins(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                  decoration: isCancelado ? TextDecoration.lineThrough : null,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: badgeBg,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  estado.toUpperCase(),
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: badgeColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${s['zone']}${s['turno'] != null && (s['turno'] as String).isNotEmpty ? ' · Turno ${s['turno']}' : ''}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              color: isCancelado ? AppColors.textMuted : AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (s['start'] != '—')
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
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: badgeBg,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        iconStatus,
                                        size: 16,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
