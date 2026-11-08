import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../data/models/zone_schedule_model.dart';
import '../../../../data/services/citizen_service.dart';

class CitizenSchedulesTab extends StatefulWidget {
  final Function(int zoneId) onSelectZone;

  const CitizenSchedulesTab({super.key, required this.onSelectZone});

  @override
  State<CitizenSchedulesTab> createState() => _CitizenSchedulesTabState();
}

class _CitizenSchedulesTabState extends State<CitizenSchedulesTab> {
  List<ZoneSchedule> _allSchedules = [];
  ZoneSchedule? _userSchedule;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  Future<void> _loadSchedules() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await CitizenService.getSchedules();
      if (!mounted) return;

      final preferredZoneId = SessionStorage.userZoneId;
      ZoneSchedule? matching;

      if (preferredZoneId != null) {
        matching = list.where((s) => s.zonaId == preferredZoneId).firstOrNull;
      }
      matching ??= list.firstOrNull;

      setState(() {
        _allSchedules = list;
        _userSchedule = matching;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo cargar la programación de recojo.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _changeZone(int newZoneId) async {
    final selected = _allSchedules.where((s) => s.zonaId == newZoneId).firstOrNull;
    if (selected != null) {
      await SessionStorage.updateUserZone(
        zonaId: selected.zonaId,
        zonaNombre: selected.zonaNombre,
      );
      setState(() {
        _userSchedule = selected;
      });
    }
  }

  String _formatTime(String time) {
    if (time.isEmpty) return '';
    final parts = time.split(':');
    if (parts.length >= 2) {
      return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
    }
    return time;
  }

  String _getDayName(int weekday) {
    switch (weekday) {
      case 1:
        return 'Lunes';
      case 2:
        return 'Martes';
      case 3:
        return 'Miércoles';
      case 4:
        return 'Jueves';
      case 5:
        return 'Viernes';
      case 6:
        return 'Sábado';
      case 7:
        return 'Domingo';
      default:
        return '';
    }
  }

  String _formatTurnosHours(List<ZoneShiftInfo> turnos) {
    if (turnos.isEmpty) return '07:00 – 10:00';
    return turnos.map((t) {
      final ini = _formatTime(t.horaInicio);
      final fin = _formatTime(t.horaFin);
      return '$ini – $fin';
    }).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_errorMessage != null || _userSchedule == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.event_busy_outlined, size: 54, color: AppColors.textMuted),
                const SizedBox(height: 16),
                Text(
                  _errorMessage ?? 'No hay información de programación disponible para tu sector.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadSchedules,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final schedule = _userSchedule!;
    final now = DateTime.now();
    final todayIso = now.weekday; // 1 = Lunes, 7 = Domingo
    final todayName = _getDayName(todayIso);

    final hasServiceToday = schedule.diasIso.contains(todayIso);
    final hoursFormatted = _formatTurnosHours(schedule.turnos);
    final todayStatusText = hasServiceToday ? hoursFormatted : 'Sin servicio';

    final daysOfWeek = [
      {'iso': 1, 'name': 'Lunes'},
      {'iso': 2, 'name': 'Martes'},
      {'iso': 3, 'name': 'Miércoles'},
      {'iso': 4, 'name': 'Jueves'},
      {'iso': 5, 'name': 'Viernes'},
      {'iso': 6, 'name': 'Sábado'},
      {'iso': 7, 'name': 'Domingo'},
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadSchedules,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
          children: [
            // Barra de Sector y Selector
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Horario de Recolección',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Sector: ${schedule.zonaNombre}',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_allSchedules.length > 1)
                  PopupMenuButton<int>(
                    tooltip: 'Cambiar sector de consulta',
                    onSelected: _changeZone,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppStyles.cardShadow,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.swap_horiz, size: 16, color: AppColors.primaryDark),
                          const SizedBox(width: 4),
                          Text(
                            'Cambiar sector',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    itemBuilder: (ctx) => _allSchedules.map((s) {
                      final isSelected = s.zonaId == schedule.zonaId;
                      return PopupMenuItem<int>(
                        value: s.zonaId,
                        child: Row(
                          children: [
                            Icon(
                              isSelected ? Icons.check_circle : Icons.circle_outlined,
                              size: 16,
                              color: isSelected ? AppColors.primary : AppColors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${s.zonaCodigo} - ${s.zonaNombre}',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // 1. Tarjeta Verde Superior: Hoy es [Día] / Horario o Sin Servicio (Idéntico a Figma/Imagen)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF277B3C), // Verde institucional
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF277B3C).withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Ícono de calendario en contorno amarillo/ámbar
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.calendar_today_rounded,
                      color: Color(0xFFFBBF24), // Ámbar / amarillo
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hoy es $todayName',
                          style: GoogleFonts.poppins(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          todayStatusText,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. Tarjeta con los 7 días de la semana (Lunes a Domingo)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: AppStyles.cardShadow,
              ),
              child: Column(
                children: daysOfWeek.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final d = entry.value;
                  final iso = d['iso'] as int;
                  final name = d['name'] as String;
                  final isToday = (iso == todayIso);
                  final hasService = schedule.diasIso.contains(iso);
                  final isLast = idx == daysOfWeek.length - 1;

                  final zoneText = hasService ? schedule.zonaNombre : '—';
                  final hoursText = hasService ? hoursFormatted : 'Sin servicio';

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Lado Izquierdo: Nombre del Día + Pill "Hoy"
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: GoogleFonts.poppins(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: isToday ? const Color(0xFF277B3C) : AppColors.textPrimary,
                                  ),
                                ),
                                if (isToday) ...[
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFBBF24), // Ámbar suave
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Hoy',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: const Color(0xFF78350F),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),

                            // Lado Derecho: Zona + Horario o Sin Servicio
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  zoneText,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  hoursText,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14.5,
                                    fontWeight: hasService ? FontWeight.bold : FontWeight.w500,
                                    color: hasService ? AppColors.textPrimary : AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (!isLast)
                        const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                    ],
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 18),

            // Botón de acción: Ver en mapa
            ElevatedButton.icon(
              onPressed: () => widget.onSelectZone(schedule.zonaId),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: Text(
                'Ver camión y ruta de mi sector en el mapa',
                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
