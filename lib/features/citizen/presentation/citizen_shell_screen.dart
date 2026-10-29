import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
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
    final titles = [
      'Seguimiento en Vivo de Camiones',
      'Horarios de Recolección por Zona',
      'Mi Perfil Ciudadano',
    ];

    final tabs = [
      CitizenMapTab(
        key: ValueKey(_selectedZoneIdForMap),
        initialZoneId: _selectedZoneIdForMap,
      ),
      CitizenSchedulesTab(
        onSelectZone: _onSelectZoneFromSchedules,
      ),
      const CitizenProfileTab(),
    ];

    return Scaffold(
      backgroundColor: AppTheme.fondo,
      appBar: AppBar(
        title: Text(titles[_currentIndex]),
        centerTitle: true,
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) {
          setState(() {
            _currentIndex = idx;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'En Vivo',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule),
            label: 'Horarios',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
