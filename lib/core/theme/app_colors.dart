import 'package:flutter/material.dart';

/// Clase Maestra de Colores de EcoRutas.
/// Basada exactamente en la paleta oficial "Verde y Ámbar" del diseño Figma (App.tsx):
/// bg: #FAF7EE, surface: #FFFFFF, primary: #6B8F47, primaryDark: #3F5629,
/// primaryDarkest: #2E3B23, secondaryLight: #FBEFD2, secondaryBorder: #F0DFB0,
/// onPrimaryMuted: #E4D9B0, accent: #F6D998, accentText: #3D2C00,
/// title: #2E3B23, subtitle: #7A7A5C, tertiary: #ADAA92
class AppColors {
  // Fondos y Lienzos (Canvas)
  static const Color background = Color(0xFFFAF7EE);
  static const Color backgroundWarm = Color(0xFFFAF7EE);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFFBEFD2);

  // Paleta Oficial "Verde y Ámbar"
  static const Color primary = Color(0xFF6B8F47); // Verde Oliva Oficial
  static const Color primaryDark = Color(0xFF3F5629); // Verde Oscuro (Cabeceras)
  static const Color primaryDarkest = Color(0xFF2E3B23); // Verde Bosque Muy Oscuro (Títulos)
  static const Color primaryLight = Color(0xFF88AF62);
  static const Color primarySoft = Color(0xFFEFF5EA);

  // Acentos Ámbar / Mostaza
  static const Color accent = Color(0xFFF6D998); // Ámbar / Mostaza
  static const Color accentText = Color(0xFF3D2C00);
  static const Color secondaryLight = Color(0xFFFBEFD2); // Ámbar suave
  static const Color secondaryBorder = Color(0xFFF0DFB0); // Borde cálido
  static const Color onPrimaryMuted = Color(0xFFE4D9B0); // Texto ámbar suave

  // Alias compatibles con código previo
  static const Color amber = Color(0xFFF6D998);
  static const Color amberDark = Color(0xFFD97706);
  static const Color amberLight = Color(0xFFFBEFD2);
  static const Color amberBorder = Color(0xFFF0DFB0);

  // Bordes y Divisiones
  static const Color border = Color(0xFFF0DFB0);
  static const Color borderWarm = Color(0xFFF0DFB0);

  // Textos y Contraste
  static const Color textPrimary = Color(0xFF2E3B23); // title
  static const Color textSecondary = Color(0xFF7A7A5C); // subtitle
  static const Color textMuted = Color(0xFFADAA92); // tertiary
  static const Color textOnPrimary = Colors.white;

  // Estados
  static const Color success = Color(0xFF6B8F47);
  static const Color successLight = Color(0xFFDCFCE7);
  static const Color successBorder = Color(0xFF86EFAC);

  static const Color error = Color(0xFFDC2626);
  static const Color errorLight = Color(0xFFFEE2E2);
  static const Color errorBorder = Color(0xFFFCA5A5);

  static const Color warning = Color(0xFFD97706);
  static const Color warningLight = Color(0xFFFEF3C7);

  // Alias directos de Figma App.tsx
  static const Color bg = Color(0xFFFAF7EE);
  static const Color title = Color(0xFF2E3B23);
  static const Color subtitle = Color(0xFF7A7A5C);
  static const Color tertiary = Color(0xFFADAA92);
}
