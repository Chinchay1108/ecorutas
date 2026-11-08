import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../data/models/shift_model.dart';

class WorkerSchedulesScreen extends StatefulWidget {
  final ShiftAssignment? currentShift;

  const WorkerSchedulesScreen({super.key, this.currentShift});

  @override
  State<WorkerSchedulesScreen> createState() => _WorkerSchedulesScreenState();
}

class _WorkerSchedulesScreenState extends State<WorkerSchedulesScreen> {
  late List<Map<String, dynamic>> _shifts;

  @override
  void initState() {
    super.initState();
    _shifts = [];
    if (widget.currentShift != null && widget.currentShift!.hasSchedule) {
      final s = widget.currentShift!;
      int streets = 0;
      if (s.zona != null) {
        for (final r in s.zona!.rutas) {
          streets += r.puntos.length;
        }
      }
      _shifts.add({
        'date': s.fecha.isNotEmpty ? s.fecha : 'Hoy',
        'zone': s.zona?.nombre ?? 'Sector asignado',
        'start': s.horaInicioPersonal ?? (s.horarioTurno.contains('-') ? s.horarioTurno.split('-')[0].trim() : '06:45'),
        'end': s.horaFinPersonal ?? (s.horarioTurno.contains('-') ? s.horarioTurno.split('-')[1].trim() : '09:30'),
        'streets': streets,
        'status': s.estadoTurnoPersonal == 'Finalizado' ? 'done' : 'pending',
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
              child: _shifts.isEmpty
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
                              'No tienes más turnos programados en el calendario actual.',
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
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _shifts.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final s = _shifts[index];
                        final isDone = s['status'] == 'done';

                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                            boxShadow: AppStyles.cardShadow,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s['date'] as String,
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${s['zone']}${s['streets'] != null && (s['streets'] as int) > 0 ? ' · ${s['streets']} calles' : ''}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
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
                              const SizedBox(width: 12),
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
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
