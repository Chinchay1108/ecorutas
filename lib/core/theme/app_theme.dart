import 'package:flutter/material.dart';

class AppTheme {
  // Paleta oficial del panel administrativo EcoRutas:
  // Fondo:           #FAF7EE (Canvas / Fondo cálido natural)
  // Principal:       #6B8F47 (Verde Oliva corporativo / Botones y acentos)
  // PrincipalHover:  #557238
  // Secundario:      #F6D998 (Arena / Mostaza suave / Badges)
  // Títulos:         #2E3B23 (Verde Bosque muy oscuro / Máximo contraste)
  // Subtítulos:      #7A7A5C (Tierra neutra / Texto secundario)
  // Borde / Líneas:  #EDEBE1
  // Tarjetas:        #FFFFFF (Blanco puro con relieve y borde)

  static const Color fondo = Color(0xFFFAF7EE);
  static const Color principal = Color(0xFF6B8F47);
  static const Color principalHover = Color(0xFF557238);
  static const Color secundario = Color(0xFFF6D998);
  static const Color titulos = Color(0xFF2E3B23);
  static const Color subtitulos = Color(0xFF7A7A5C);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color cardBorder = Color(0xFFEDEBE1);
  static const Color errorColor = Color(0xFFDC2626);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: fondo,
      colorScheme: ColorScheme(
        brightness: Brightness.light,
        primary: principal,
        onPrimary: Colors.white,
        secondary: secundario,
        onSecondary: titulos,
        error: errorColor,
        onError: Colors.white,
        surface: cardBg,
        onSurface: titulos,
        surfaceContainerHighest: cardBorder,
        onSurfaceVariant: subtitulos,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: fondo,
        foregroundColor: titulos,
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: titulos,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.2,
        ),
        iconTheme: IconThemeData(color: titulos),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 1.5,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: cardBorder, width: 1.2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: const TextStyle(color: subtitulos),
        hintStyle: const TextStyle(color: subtitulos),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: principal, width: 2.0),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: principal,
          foregroundColor: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        elevation: 3,
        shadowColor: Colors.black12,
        indicatorColor: principal.withValues(alpha: 0.18),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: principal, size: 24);
          }
          return const IconThemeData(color: subtitulos, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: titulos,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            );
          }
          return const TextStyle(
            color: subtitulos,
            fontWeight: FontWeight.normal,
            fontSize: 12,
          );
        }),
      ),
    );
  }

  // Mantenemos la misma paleta institucional para evitar fondos negros sin contraste
  static ThemeData get darkTheme => lightTheme;
}
