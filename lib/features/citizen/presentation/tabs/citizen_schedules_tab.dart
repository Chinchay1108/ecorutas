import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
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
  List<ZoneSchedule> _filteredSchedules = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  Future<void> _loadSchedules() async {
    setState(() => _isLoading = true);
    try {
      final list = await CitizenService.getSchedules();
      if (mounted) {
        setState(() {
          _allSchedules = list;
          _filterList();
        });
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _filterList() {
    if (_searchQuery.trim().isEmpty) {
      _filteredSchedules = List.from(_allSchedules);
    } else {
      final q = _searchQuery.toLowerCase();
      _filteredSchedules = _allSchedules.where((s) {
        return s.zonaNombre.toLowerCase().contains(q) || s.zonaCodigo.toLowerCase().contains(q);
      }).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.fondo,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.principal))
          : RefreshIndicator(
              color: AppTheme.principal,
              onRefresh: _loadSchedules,
              child: ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  // Buscador de Zonas
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Buscar por sector o zona...',
                      hintStyle: const TextStyle(color: AppTheme.subtitulos),
                      prefixIcon: const Icon(Icons.search, color: AppTheme.principal),
                      filled: true,
                      fillColor: AppTheme.cardBg,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.cardBorder, width: 1.2),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.cardBorder, width: 1.2),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.principal, width: 2.0),
                      ),
                    ),
                    style: const TextStyle(color: AppTheme.titulos, fontWeight: FontWeight.w600),
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                        _filterList();
                      });
                    },
                  ),
                  const SizedBox(height: 16),

                  if (_filteredSchedules.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Center(
                        child: Text(
                          'No se encontraron zonas que coincidan con la búsqueda.',
                          style: TextStyle(color: AppTheme.subtitulos, fontSize: 14),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else
                    ..._filteredSchedules.map((schedule) {
                      Color statusColor = AppTheme.titulos;
                      Color statusBg = AppTheme.secundario.withValues(alpha: 0.4);
                      if (schedule.estadoHoy == 'En recorrido ahora') {
                        statusColor = Colors.white;
                        statusBg = AppTheme.principal;
                      } else if (schedule.estadoHoy == 'Programado para hoy') {
                        statusColor = AppTheme.titulos;
                        statusBg = AppTheme.secundario;
                      } else if (schedule.estadoHoy == 'Recorrido finalizado') {
                        statusColor = AppTheme.subtitulos;
                        statusBg = const Color(0xFFE2E8F0);
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppTheme.cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.cardBorder, width: 1.2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      schedule.zonaNombre,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 17,
                                        color: AppTheme.titulos,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: statusBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      schedule.estadoHoy,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              // Días de recolección
                              const Text(
                                'DÍAS DE RECOLECCIÓN',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.subtitulos,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [1, 2, 3, 4, 5, 6, 7].map((isoDay) {
                                  final isActive = schedule.diasIso.contains(isoDay);
                                  final labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
                                  return Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: isActive ? AppTheme.principal : AppTheme.fondo,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isActive ? AppTheme.principal : AppTheme.cardBorder,
                                        width: 1.2,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      labels[isoDay - 1],
                                      style: TextStyle(
                                        color: isActive ? Colors.white : AppTheme.subtitulos,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 14),

                              // Turnos y Horarios
                              const Text(
                                'TURNOS Y HORARIOS',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.subtitulos,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: schedule.turnos.map((t) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppTheme.fondo,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppTheme.cardBorder, width: 1.2),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: AppTheme.principal,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${t.nombre}: ${t.horaInicio} - ${t.horaFin}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.titulos,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 12),

                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () => widget.onSelectZone(schedule.zonaId),
                                  icon: const Icon(Icons.map_outlined, size: 18, color: AppTheme.principal),
                                  label: const Text(
                                    'Ver ruta y camión en mapa',
                                    style: TextStyle(
                                      color: AppTheme.principal,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}
