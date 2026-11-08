import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/eco_button.dart';
import '../../../../core/widgets/eco_incident_dialog.dart';
import '../../../../data/models/worker_incident_model.dart';
import '../../../../data/services/worker_incident_service.dart';

/// Pestaña "Notas" (Bitácora & Historial de Novedades del Turno).
/// Permite consultar las incidencias registradas y añadir nuevas observaciones generales.
class WorkerNotesTab extends StatelessWidget {
  const WorkerNotesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ValueListenableBuilder<List<WorkerIncident>>(
        valueListenable: WorkerIncidentService.incidentsNotifier,
        builder: (context, incidents, _) {
          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // Botón Superior para Añadir Nota General
              EcoButton(
                text: 'Registrar Nueva Observación',
                icon: Icons.add_comment_outlined,
                backgroundColor: AppColors.primary,
                onPressed: () => EcoIncidentDialog.show(context, autoCaptureGps: false),
              ),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('BITÁCORA DE NOVEDADES DEL TURNO', style: AppTypography.labelUppercase),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${incidents.length} reporte(s)',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (incidents.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: AppStyles.cardDecoration,
                  child: Column(
                    children: [
                      Icon(Icons.notes_outlined, size: 48, color: AppColors.textMuted),
                      const SizedBox(height: 12),
                      Text(
                        'Sin novedades registradas',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Cualquier incidente en ruta o nota operativa aparecerá aquí.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                )
              else
                ...incidents.map((inc) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: AppStyles.cardDecoration,
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.amberLight,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.amberBorder),
                                ),
                                child: Text(
                                  inc.tipo,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.amberDark,
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.access_time, size: 14, color: AppColors.textMuted),
                                  const SizedBox(width: 4),
                                  Text(
                                    inc.hora,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            inc.descripcion,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                              height: 1.35,
                            ),
                          ),
                          if (inc.lat != null && inc.lng != null) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(Icons.location_on_outlined, size: 14, color: AppColors.primary),
                                const SizedBox(width: 4),
                                Text(
                                  'GPS: ${inc.lat!.toStringAsFixed(4)}, ${inc.lng!.toStringAsFixed(4)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
