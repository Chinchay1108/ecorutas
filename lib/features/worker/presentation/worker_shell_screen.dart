import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/storage/session_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/services/worker_service.dart';
import 'screens/worker_notifications_screen.dart';
import 'screens/worker_profile_screen.dart';
import 'tabs/worker_notes_tab.dart';
import 'tabs/worker_route_map_tab.dart';
import 'tabs/worker_shift_tab.dart';

class WorkerShellScreen extends StatefulWidget {
  const WorkerShellScreen({super.key});

  @override
  State<WorkerShellScreen> createState() => _WorkerShellScreenState();
}

class _WorkerShellScreenState extends State<WorkerShellScreen> {
  int _currentIndex = 0;
  String _shiftScheduleText = 'Consultando...';

  @override
  void initState() {
    super.initState();
    _fetchQuickShiftInfo();
  }

  Future<void> _fetchQuickShiftInfo() async {
    try {
      final shift = await WorkerService.getShiftToday();
      if (mounted) {
        setState(() {
          if (shift.hasSchedule) {
            _shiftScheduleText = shift.horarioTurno.isNotEmpty
                ? '${shift.turno} (${shift.horarioTurno})'
                : shift.turno;
          } else {
            _shiftScheduleText = 'Sin programación activa';
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _shiftScheduleText = 'Turno Operativo');
      }
    }
  }

  String _formatHeaderDate(DateTime dt) {
    const meses = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    return '${dt.day} de ${meses[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final user = SessionStorage.user ?? {};
    final nombre = user['nombre_completo']?.toString() ?? user['nombres']?.toString() ?? 'Carlos Ruiz';
    final initialLetter = nombre.isNotEmpty ? nombre[0].toUpperCase() : 'C';

    final tabs = [
      WorkerShiftTab(
        onNavigateToRoute: () => setState(() => _currentIndex = 1),
      ),
      const WorkerRouteMapTab(),
      const WorkerNotesTab(),
    ];

    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Cabecera Institucional "Verde y Ámbar" (App.tsx)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: Column(
                children: [
                  // Fila 1: Logo + Nombre + Notificaciones + Avatar + Salir
                  Row(
                    children: [
                      // Logo EcoRutas en Ámbar
                      const Icon(Icons.local_shipping_rounded, color: AppColors.accent, size: 26),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'EcoRutas',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.2,
                              ),
                            ),
                            Text(
                              'Portal Trabajador · $nombre',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                color: AppColors.onPrimaryMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Botón Notificaciones (Navega a Pantalla Completa)
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const WorkerNotificationsScreen()),
                          );
                        },
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.notifications_none_rounded, color: AppColors.secondaryBorder, size: 20),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Avatar de Usuario (Navega a Pantalla Completa de Perfil)
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const WorkerProfileScreen()),
                          );
                        },
                        child: CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.accent,
                          child: Text(
                            initialLetter,
                            style: GoogleFonts.poppins(
                              color: AppColors.accentText,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Sub-banner de Fecha y Horario del Turno (App.tsx)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryDarkest.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, color: AppColors.accent, size: 15),
                        const SizedBox(width: 8),
                        Text(
                          'Hoy, ${_formatHeaderDate(DateTime.now())} — ',
                          style: GoogleFonts.poppins(
                            color: AppColors.secondaryBorder,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          'Turno: $_shiftScheduleText',
                          style: GoogleFonts.poppins(
                            color: AppColors.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Contenedor Canvas Inferior con Pestañas
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    // Barra de Navegación de 3 Píldoras (Mi Turno / Ruta / Notas)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Container(
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.secondaryLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.secondaryBorder),
                        ),
                        child: Row(
                          children: [
                            _buildPillTab(
                              index: 0,
                              icon: Icons.access_time_filled_rounded,
                              label: 'Mi Turno',
                            ),
                            _buildPillTab(
                              index: 1,
                              icon: Icons.alt_route_rounded,
                              label: 'Ruta',
                            ),
                            _buildPillTab(
                              index: 2,
                              icon: Icons.chat_bubble_outline_rounded,
                              label: 'Notas',
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Contenido Activo de la Pestaña
                    Expanded(
                      child: IndexedStack(
                        index: _currentIndex,
                        children: tabs,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillTab({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _currentIndex = index;
          });
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryDark : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: isSelected ? Border.all(color: AppColors.primaryDark) : null,
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primaryDark.withValues(alpha: 0.25),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? AppColors.accent : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
