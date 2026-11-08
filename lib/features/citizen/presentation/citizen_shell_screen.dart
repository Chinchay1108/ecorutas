import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/storage/session_storage.dart';
import '../../../core/theme/app_colors.dart';
import 'screens/citizen_notifications_screen.dart';
import 'tabs/citizen_community_tab.dart';
import 'tabs/citizen_map_tab.dart';
import 'tabs/citizen_profile_tab.dart';
import 'tabs/citizen_schedules_tab.dart';

class CitizenShellScreen extends StatefulWidget {
  final int? initialZoneId;

  const CitizenShellScreen({super.key, this.initialZoneId});

  @override
  State<CitizenShellScreen> createState() => _CitizenShellScreenState();
}

class _CitizenShellScreenState extends State<CitizenShellScreen> {
  int _currentIndex = 0;
  int? _selectedZoneIdForMap;

  @override
  void initState() {
    super.initState();
    _selectedZoneIdForMap = widget.initialZoneId;
  }

  void _onSelectZoneFromSchedules(int zoneId) {
    setState(() {
      _selectedZoneIdForMap = zoneId;
      _currentIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = SessionStorage.user ?? {};
    final nombre = user['nombres'] ?? user['nombre_completo'] ?? 'Vecino';
    final initialLetter = (nombre.toString().isNotEmpty) ? nombre.toString()[0].toUpperCase() : 'V';
    final zonaNombre = user['zona_nombre']?.toString() ?? 'Zona Chiclayo';

    final tabs = [
      CitizenMapTab(
        key: ValueKey(_selectedZoneIdForMap),
        initialZoneId: _selectedZoneIdForMap,
      ),
      CitizenCommunityTab(
        zoneName: zonaNombre,
      ),
      CitizenSchedulesTab(
        onSelectZone: _onSelectZoneFromSchedules,
      ),
      const CitizenProfileTab(),
    ];

    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Cabecera Institucional "Verde y Ámbar"
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: Row(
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
                          'Portal Vecinal · $nombre',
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

                  // Botón de Notificaciones con Badge reactivo
                  ValueListenableBuilder<int>(
                    valueListenable: NotificationService.unreadCountNotifier,
                    builder: (context, unreadCount, _) {
                      return GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const CitizenNotificationsScreen()),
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
                            if (unreadCount > 0)
                              Positioned(
                                top: -2,
                                right: -2,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: AppColors.accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    unreadCount > 9 ? '9+' : '$unreadCount',
                                    style: GoogleFonts.poppins(
                                      color: AppColors.accentText,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),

                  // Avatar de Usuario (Lleva a la pestaña de Perfil)
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _currentIndex = 3;
                      });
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
            ),

            // Contenido Principal de Pestañas
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                clipBehavior: Clip.antiAlias,
                child: IndexedStack(
                  index: _currentIndex,
                  children: tabs,
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) {
          setState(() {
            _currentIndex = idx;
          });
        },
        backgroundColor: Colors.white,
        indicatorColor: AppColors.secondaryLight,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map, color: AppColors.primaryDark),
            label: 'En Vivo',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum, color: AppColors.primaryDark),
            label: 'Comunidad',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month, color: AppColors.primaryDark),
            label: 'Horarios',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: AppColors.primaryDark),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
