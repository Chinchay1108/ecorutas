import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class TruckMarkerHelper {
  static BitmapDescriptor? _cachedTruckIcon;
  static BitmapDescriptor? _cachedHomeIcon;
  static final Map<String, BitmapDescriptor> _cachedRouteIcons = {};

  static BitmapDescriptor? get cachedTruckIcon => _cachedTruckIcon;
  static BitmapDescriptor? get cachedHomeIcon => _cachedHomeIcon;
  static BitmapDescriptor? getCachedRoutePointIcon(String tipo) => _cachedRouteIcons[tipo];

  /// Pre-genera todos los íconos personalizados al iniciar la app para que iOS y Android
  /// los tengan disponibles sincrónicamente en el primer frame del mapa.
  static Future<void> preload() async {
    try {
      await getTruckMarker();
      await getHomeMarker();
      await getRoutePointMarker('inicio');
      await getRoutePointMarker('fin');
      await getRoutePointMarker('paso');
    } catch (e) {
      debugPrint('Error precargando iconos de mapa: $e');
    }
  }

  /// Retorna el BitmapDescriptor con el diseño de camioncito de basura EcoRutas.
  /// Se genera una sola vez en memoria y se cachea para máximo rendimiento.
  static Future<BitmapDescriptor> getTruckMarker({double size = 144}) async {
    if (_cachedTruckIcon != null) {
      return _cachedTruckIcon!;
    }

    final pictureRecorder = ui.PictureRecorder();
    final canvas = Canvas(pictureRecorder);
    final scale = size / 120.0;
    canvas.scale(scale, scale);

    const center = Offset(60, 60);
    const radius = 50.0;

    // 1. Sombra suave exterior
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawCircle(center.translate(0, 3.5), radius, shadowPaint);

    // 2. Anillo exterior blanco (borde nítido)
    final ringPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius + 2.5, ringPaint);

    // 3. Fondo circular verde EcoRutas (gradiente esmeralda a verde oscuro)
    final bgPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(60, 10),
        const Offset(60, 110),
        [const Color(0xFF16A34A), const Color(0xFF15803D)],
      );
    canvas.drawCircle(center, radius, bgPaint);

    // 4. Borde interno sutil
    final innerBorder = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius - 1.5, innerBorder);

    // 5. Sombra en el suelo bajo las ruedas del camión
    final groundShadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(60, 85), width: 68, height: 6),
      groundShadow,
    );

    // 6. Tolva / Compactador trasero (Cuerpo blanco del camión recolector)
    final compactorPath = Path()
      ..moveTo(31, 48) // esquina superior trasera
      ..lineTo(68, 48) // unión superior con cabina
      ..lineTo(68, 76) // unión inferior
      ..lineTo(28, 76) // base inferior trasera
      ..lineTo(24, 64) // ángulo diagonal del recolector de residuos
      ..lineTo(26, 52) // curva superior trasera
      ..close();

    final truckBodyPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(compactorPath, truckBodyPaint);

    // Líneas/nervios de compresión del furgón
    final ribPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawLine(const Offset(43, 49), const Offset(43, 75), ribPaint);
    canvas.drawLine(const Offset(55, 49), const Offset(55, 75), ribPaint);

    // Emblema de Reciclaje Verde en el lateral del furgón
    final emblemBgPaint = Paint()
      ..color = const Color(0xFFDCFCE7)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(49, 62), 6.5, emblemBgPaint);

    final emblemRingPaint = Paint()
      ..color = const Color(0xFF16A34A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(const Offset(49, 62), 6.5, emblemRingPaint);

    // Flechas / Ícono de reciclaje dibujado
    final recyclePaint = Paint()
      ..color = const Color(0xFF15803D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    final rPath = Path()
      ..addArc(Rect.fromCircle(center: const Offset(49, 62), radius: 4), 0, 4.5);
    canvas.drawPath(rPath, recyclePaint);

    // 7. Cabina delantera
    final cabPath = Path()
      ..moveTo(69, 54)
      ..lineTo(83, 54) // techo
      ..lineTo(91, 63) // parabrisas inclinado
      ..lineTo(93, 70) // trompa
      ..lineTo(93, 76) // paragolpe delantero
      ..lineTo(69, 76)
      ..close();
    canvas.drawPath(cabPath, truckBodyPaint);

    // Parabrisas de la cabina (azul celeste brillante)
    final glassPath = Path()
      ..moveTo(73, 56.5)
      ..lineTo(82, 56.5)
      ..lineTo(88, 63.5)
      ..lineTo(73, 63.5)
      ..close();
    final glassPaint = Paint()
      ..color = const Color(0xFF38BDF8)
      ..style = PaintingStyle.fill;
    canvas.drawPath(glassPath, glassPaint);

    // Parachoques y chasis inferior oscuro
    final bumperPaint = Paint()
      ..color = const Color(0xFF334155)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(89, 72, 5, 4.5), const Radius.circular(1.5)),
      bumperPaint,
    );

    // Faro delantero (amarillo ámbar)
    final lightPaint = Paint()
      ..color = const Color(0xFFFDE047)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(92, 68), 1.8, lightPaint);

    // Circulina / Luz de emergencia ámbar sobre la cabina
    final beaconPaint = Paint()
      ..color = const Color(0xFFF59E0B)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(75, 51.5, 5, 3), const Radius.circular(1.5)),
      beaconPaint,
    );

    // Tubo de escape / unión
    final exhaustPaint = Paint()
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(69, 47), const Offset(69, 54), exhaustPaint);

    // 8. Ruedas (2 traseras y 1 delantera)
    void drawWheel(double cx, double cy) {
      // Llanta negra
      canvas.drawCircle(Offset(cx, cy), 6.5, Paint()..color = const Color(0xFF1E293B));
      // Rin plateado
      canvas.drawCircle(Offset(cx, cy), 3.4, Paint()..color = const Color(0xFFE2E8F0));
      // Tapa central oscura
      canvas.drawCircle(Offset(cx, cy), 1.3, Paint()..color = const Color(0xFF64748B));
    }

    drawWheel(41, 78); // Rueda trasera 1
    drawWheel(57, 78); // Rueda trasera 2
    drawWheel(83, 78); // Rueda delantera

    // 9. Punto de señal en vivo pulsante (arriba a la derecha)
    final pulseRing = Paint()
      ..color = const Color(0xFF86EFAC).withValues(alpha: 0.7)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(88, 30), 6, pulseRing);

    final pulseDot = Paint()
      ..color = const Color(0xFF22C55E)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(const Offset(88, 30), 3.5, pulseDot);

    final pulseBorder = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(const Offset(88, 30), 3.5, pulseBorder);

    // Finalizar grabación y convertir a PNG con dimensiones explícitas (compatible con iOS Retina y Android)
    final picture = pictureRecorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    if (byteData == null) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
    }

    _cachedTruckIcon = BitmapDescriptor.bytes(
      byteData.buffer.asUint8List(),
      width: 48,
      height: 48,
    );
    return _cachedTruckIcon!;
  }

  /// Genera un marcador circular limpio para puntos de ruta (inicio, fin, paso),
  /// evitando que iOS o Android muestren punteros rojos genéricos que se confundan con el camión.
  static Future<BitmapDescriptor> getRoutePointMarker(String tipo) async {
    if (_cachedRouteIcons.containsKey(tipo)) {
      return _cachedRouteIcons[tipo]!;
    }

    const double size = 72.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const center = Offset(36, 36);

    final Color mainColor = tipo == 'inicio'
        ? const Color(0xFF16A34A)
        : tipo == 'fin'
            ? const Color(0xFF0F172A)
            : const Color(0xFF0284C7);
    final double radius = (tipo == 'inicio' || tipo == 'fin') ? 22.0 : 14.0;

    // Borde blanco exterior
    canvas.drawCircle(
      center,
      radius + 4,
      Paint()..color = Colors.white,
    );

    // Círculo principal
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = mainColor,
    );

    // Punto central blanco
    canvas.drawCircle(
      center,
      (tipo == 'inicio' || tipo == 'fin') ? 7.0 : 5.0,
      Paint()..color = Colors.white,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    if (byteData == null) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
    }

    final double logicalSize = (tipo == 'inicio' || tipo == 'fin') ? 24.0 : 16.0;
    final descriptor = BitmapDescriptor.bytes(
      byteData.buffer.asUint8List(),
      width: logicalSize,
      height: logicalSize,
    );
    _cachedRouteIcons[tipo] = descriptor;
    return descriptor;
  }

  /// Genera un marcador circular para el domicilio del ciudadano.
  static Future<BitmapDescriptor> getHomeMarker() async {
    if (_cachedHomeIcon != null) {
      return _cachedHomeIcon!;
    }

    const double size = 96.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const center = Offset(48, 48);

    // Borde blanco
    canvas.drawCircle(center, 34, Paint()..color = Colors.white);
    // Fondo verde oscuro institucional
    canvas.drawCircle(center, 30, Paint()..color = const Color(0xFF15803D));

    // Techo de casa blanco
    final roof = Path()
      ..moveTo(48, 28)
      ..lineTo(31, 44)
      ..lineTo(36, 44)
      ..lineTo(36, 62)
      ..lineTo(60, 62)
      ..lineTo(60, 44)
      ..lineTo(65, 44)
      ..close();
    canvas.drawPath(roof, Paint()..color = Colors.white);

    // Puerta verde
    canvas.drawRect(
      const Rect.fromLTWH(44, 50, 8, 12),
      Paint()..color = const Color(0xFF15803D),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

    if (byteData == null) {
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
    }

    _cachedHomeIcon = BitmapDescriptor.bytes(
      byteData.buffer.asUint8List(),
      width: 34,
      height: 34,
    );
    return _cachedHomeIcon!;
  }
}
