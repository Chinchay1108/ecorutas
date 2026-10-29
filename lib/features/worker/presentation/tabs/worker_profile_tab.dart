import 'package:flutter/material.dart';
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/services/auth_service.dart';
import '../../../../data/services/driver_location_service.dart';
import '../../../auth/presentation/login_screen.dart';
import '../../../citizen/presentation/citizen_shell_screen.dart';

class WorkerProfileTab extends StatelessWidget {
  const WorkerProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = SessionStorage.user ?? {};

    final nombreCompleto = user['nombre_completo']?.toString() ?? 'Trabajador';
    final dni = user['dni']?.toString() ?? '';
    final cargo = user['tipo_personal']?.toString() ?? 'Operativo';
    final licencia = user['licencia']?.toString() ?? '';
    final telefono = user['telefono']?.toString() ?? '';

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Cabecera de Perfil
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: const Color(0xFFDCFCE7),
                  child: const Icon(Icons.person, size: 48, color: Color(0xFF166534)),
                ),
                const SizedBox(height: 12),
                Text(
                  nombreCompleto,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    cargo.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF166534),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Datos Personales
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('DNI'),
                  subtitle: Text(dni.isNotEmpty ? dni : 'No registrado'),
                ),
                if (licencia.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.card_membership),
                    title: const Text('Licencia de conducir'),
                    subtitle: Text(licencia),
                  ),
                if (telefono.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.phone_outlined),
                    title: const Text('Teléfono'),
                    subtitle: Text(telefono),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // SECCIÓN REQUERIDA: Iniciar / Cambiar a modo Ciudadano
          Container(
            decoration: BoxDecoration(
              color: AppTheme.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.principal, width: 1.5),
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
                    children: const [
                      Icon(Icons.home_outlined, color: AppTheme.principal),
                      SizedBox(width: 8),
                      Text(
                        'Modo Ciudadano',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.titulos,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Puedes usar la aplicación como vecino para consultar horarios de recolección y la ubicación de los camiones en tu zona.',
                    style: TextStyle(fontSize: 13, color: AppTheme.subtitulos),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () async {
                      await SessionStorage.setActiveMode('ciudadano');
                      if (!context.mounted) return;
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const CitizenShellScreen()),
                      );
                    },
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Cambiar a vista Ciudadano'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.principal,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Cerrar Sesión
          OutlinedButton.icon(
            onPressed: () async {
              DriverLocationService.stopTracking();
              await AuthService.logout();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('Cerrar Sesión', style: TextStyle(color: Colors.red)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.red),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}
