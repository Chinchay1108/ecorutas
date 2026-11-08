import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Cabecera con onda curva orgánica y logo oficial de EcoRutas.
/// Diseñada según el frame de Figma para el acceso y autenticación.
class EcoHeaderWave extends StatelessWidget {
  final double height;
  final Widget? customContent;

  const EcoHeaderWave({
    super.key,
    this.height = 240,
    this.customContent,
  });

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _WaveHeaderClipper(),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF1E572F),
              Color(0xFF144523),
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: customContent ??
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Ícono del camión en contenedor redondeado
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.local_shipping,
                      color: AppColors.amber,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Título EcoRutas
                  Text(
                    'EcoRutas',
                    style: AppTypography.titleBrand,
                  ),
                  const SizedBox(height: 2),
                  // Subtítulo
                  Text(
                    'Servicio de Recojo de Residuos',
                    style: AppTypography.subtitleBrand,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
        ),
      ),
    );
  }
}

class _WaveHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, size.height - 36);

    // Curva orgánica suave que simula una onda natural
    final firstControlPoint = Offset(size.width * 0.25, size.height);
    final firstEndPoint = Offset(size.width * 0.55, size.height - 18);
    path.quadraticBezierTo(
      firstControlPoint.dx,
      firstControlPoint.dy,
      firstEndPoint.dx,
      firstEndPoint.dy,
    );

    final secondControlPoint = Offset(size.width * 0.85, size.height - 36);
    final secondEndPoint = Offset(size.width, size.height - 12);
    path.quadraticBezierTo(
      secondControlPoint.dx,
      secondControlPoint.dy,
      secondEndPoint.dx,
      secondEndPoint.dy,
    );

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
