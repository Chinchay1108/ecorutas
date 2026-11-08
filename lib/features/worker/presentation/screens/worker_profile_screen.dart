import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../data/services/auth_service.dart';
import '../../../../data/services/driver_location_service.dart';
import '../../../auth/presentation/login_screen.dart';
import '../../../citizen/presentation/citizen_shell_screen.dart';
import 'worker_attendance_screen.dart';
import 'worker_schedules_screen.dart';

class WorkerProfileScreen extends StatefulWidget {
  const WorkerProfileScreen({super.key});

  @override
  State<WorkerProfileScreen> createState() => _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends State<WorkerProfileScreen> {
  bool _showPasswordFields = false;

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          '¿Cerrar Sesión?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Text(
          'Se detendrá el seguimiento en vivo si estuviera activo y volverás a la pantalla de ingreso.',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              DriverLocationService.stopTracking();
              await AuthService.logout();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Cerrar Sesión'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = SessionStorage.user ?? {};
    final nombreCompleto = user['nombre_completo']?.toString() ?? user['nombres']?.toString() ?? 'Carlos Ruiz';
    final initialLetter = nombreCompleto.isNotEmpty ? nombreCompleto[0].toUpperCase() : 'C';
    final cargo = user['tipo_personal']?.toString() ?? 'Personal Operativo';
    final dni = user['dni']?.toString() ?? 'No registrado';
    final telefono = user['telefono']?.toString() ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Cabecera institucional completa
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
                      'Perfil y ajustes',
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

            // Contenido scrollable
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Tarjeta principal del usuario
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppStyles.cardShadow,
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: AppColors.primaryDark,
                          child: Text(
                            initialLetter,
                            style: GoogleFonts.poppins(
                              color: AppColors.accent,
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nombreCompleto,
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Cuenta de trabajador · $cargo',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                'DNI: $dni ${telefono.isNotEmpty ? "· Tel: $telefono" : ""}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Accesos Directos a Operaciones (Asistencia y Programaciones)
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppStyles.cardShadow,
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.secondaryLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.fingerprint_rounded, color: AppColors.primaryDark, size: 20),
                          ),
                          title: Text(
                            'Control de Asistencia',
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                          subtitle: Text(
                            'Historial de todas mis Entradas y Salidas',
                            style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                          trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const WorkerAttendanceScreen()),
                            );
                          },
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        ListTile(
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.secondaryLight,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.calendar_month_outlined, color: AppColors.primaryDark, size: 20),
                          ),
                          title: Text(
                            'Todas mis Programaciones',
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                          subtitle: Text(
                            'Turnos asignados, zonas y cuadrillas',
                            style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                          trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const WorkerSchedulesScreen()),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Cambiar contraseña
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppStyles.cardShadow,
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.lock_outline, color: AppColors.primaryDark),
                          title: Text(
                            'Cambiar contraseña',
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w500, fontSize: 13.5),
                          ),
                          trailing: Icon(
                            _showPasswordFields ? Icons.expand_less : Icons.expand_more,
                            color: AppColors.textMuted,
                          ),
                          onTap: () => setState(() => _showPasswordFields = !_showPasswordFields),
                        ),
                        if (_showPasswordFields)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              children: [
                                TextField(
                                  obscureText: true,
                                  decoration: AppStyles.inputDecoration(hintText: 'Contraseña actual'),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  obscureText: true,
                                  decoration: AppStyles.inputDecoration(hintText: 'Nueva contraseña'),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: () {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Contraseña actualizada')),
                                      );
                                      setState(() => _showPasswordFields = false);
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: const Text('Guardar'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Idioma
                  Container(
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
                        Text('Idioma', style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryDark,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Text('Español', style: GoogleFonts.poppins(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Text('Quechua (pronto)', style: GoogleFonts.poppins(color: AppColors.textMuted, fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Cambiar a vista ciudadano
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppStyles.cardShadow,
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.swap_horiz_rounded, color: AppColors.primaryDark),
                      title: Text('Cambiar a vista Ciudadano', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5)),
                      subtitle: Text('Consulta horarios y mapa en vivo como vecino', style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textSecondary)),
                      trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                      onTap: () async {
                        await SessionStorage.setActiveMode('ciudadano');
                        if (!context.mounted) return;
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => const CitizenShellScreen()),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Cerrar sesión
                  OutlinedButton.icon(
                    onPressed: _confirmLogout,
                    icon: const Icon(Icons.logout, color: AppColors.error, size: 18),
                    label: Text('Cerrar sesión', style: GoogleFonts.poppins(color: AppColors.error, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
