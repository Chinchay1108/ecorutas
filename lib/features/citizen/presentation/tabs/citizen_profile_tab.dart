import 'package:flutter/material.dart';
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/services/auth_service.dart';
import '../../../auth/presentation/login_screen.dart';
import '../../../worker/presentation/worker_shell_screen.dart';

class CitizenProfileTab extends StatelessWidget {
  const CitizenProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = SessionStorage.user ?? {};
    final isWorker = SessionStorage.isWorker;

    final nombreCompleto = user['nombre_completo']?.toString() ?? 'Ciudadano';
    final dni = user['dni']?.toString() ?? '';
    final email = user['email']?.toString() ?? '';
    final telefono = user['telefono']?.toString() ?? '';
    final direccion = user['direccion']?.toString() ?? '';

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: const Color(0xFFE0F2FE),
                  child: const Icon(Icons.person_pin, size: 48, color: Color(0xFF0369A1)),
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
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isWorker ? 'MODO CIUDADANO (PERSONAL ACTIVO)' : 'CIUDADANO',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0369A1),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // SECCIÓN REQUERIDA: Si es trabajador usando la vista de ciudadano, permitir volver
          if (isWorker) ...[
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
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.badge_outlined, color: AppTheme.principal),
                      SizedBox(width: 8),
                      Text(
                        'Retornar a Modo Trabajador',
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
                    'Estás navegando en modo vecino. Puedes regresar a tu panel operativo para gestionar tu asistencia y turno.',
                    style: TextStyle(fontSize: 13, color: AppTheme.subtitulos),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () async {
                      await SessionStorage.setActiveMode('trabajador');
                      if (!context.mounted) return;
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const WorkerShellScreen()),
                      );
                    },
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Volver a vista Trabajador'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.principal,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Datos del Ciudadano
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                if (dni.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: const Text('DNI'),
                    subtitle: Text(dni),
                  ),
                if (email.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.email_outlined),
                    title: const Text('Correo electrónico'),
                    subtitle: Text(email),
                  ),
                if (telefono.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.phone_outlined),
                    title: const Text('Teléfono'),
                    subtitle: Text(telefono),
                  ),
                ListTile(
                  leading: const Icon(Icons.location_city_outlined),
                  title: const Text('Sector / Zona de Cobertura'),
                  subtitle: Text(SessionStorage.userZoneNombre ?? 'Sector Municipal'),
                ),
                if (direccion.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: const Text('Dirección registrada'),
                    subtitle: Text(direccion),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Cerrar Sesión
          OutlinedButton.icon(
            onPressed: () async {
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
