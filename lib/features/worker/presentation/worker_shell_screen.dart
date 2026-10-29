import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import 'tabs/worker_attendance_tab.dart';
import 'tabs/worker_profile_tab.dart';
import 'tabs/worker_route_map_tab.dart';
import 'tabs/worker_shift_tab.dart';

class WorkerShellScreen extends StatefulWidget {
  const WorkerShellScreen({super.key});

  @override
  State<WorkerShellScreen> createState() => _WorkerShellScreenState();
}

class _WorkerShellScreenState extends State<WorkerShellScreen> {
  int _currentIndex = 0;

  void _navigateToAttendance() {
    setState(() {
      _currentIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final titles = [
      'Mi Turno Operativo',
      'Control de Asistencia',
      'Ruta y Seguimiento GPS',
      'Mi Perfil de Personal',
    ];

    final tabs = [
      WorkerShiftTab(onNavigateToAttendance: _navigateToAttendance),
      const WorkerAttendanceTab(),
      const WorkerRouteMapTab(),
      const WorkerProfileTab(),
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
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Turno',
          ),
          NavigationDestination(
            icon: Icon(Icons.fingerprint_outlined),
            selectedIcon: Icon(Icons.fingerprint),
            label: 'Asistencia',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Ruta',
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
