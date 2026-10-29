import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/shift_model.dart';
import '../../../../data/services/driver_location_service.dart';
import '../../../../data/services/worker_service.dart';

class WorkerRouteMapTab extends StatefulWidget {
  const WorkerRouteMapTab({super.key});

  @override
  State<WorkerRouteMapTab> createState() => _WorkerRouteMapTabState();
}

class _WorkerRouteMapTabState extends State<WorkerRouteMapTab> {
  final MapController _mapController = MapController();
  ShiftAssignment? _shift;
  bool _isLoading = true;

  // Centro por defecto: Chiclayo, Perú
  LatLng _center = const LatLng(-6.77137, -79.84088);

  List<LatLng> _polygonPoints = [];
  final List<LatLng> _routePoints = [];
  final List<Marker> _markers = [];

  @override
  void initState() {
    super.initState();
    _loadShiftAndPrepareMap();
  }

  Future<void> _loadShiftAndPrepareMap() async {
    setState(() => _isLoading = true);

    try {
      final shift = await WorkerService.getShiftToday();
      _shift = shift;

      if (shift.zona != null) {
        _parsePolygon(shift.zona!.perimetroGeoJson);
        _buildRoutePoints(shift.zona!.rutas);
      }
    } catch (_) {}

    // Intentar centrar en la posicion GPS actual
    try {
      final pos = await Geolocator.getLastKnownPosition();
      if (pos != null && mounted) {
        _center = LatLng(pos.latitude, pos.longitude);
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _parsePolygon(String? geoJsonStr) {
    if (geoJsonStr == null || geoJsonStr.isEmpty) return;

    try {
      final decoded = jsonDecode(geoJsonStr) as Map<String, dynamic>;
      final type = decoded['type'] as String?;
      final coords = decoded['coordinates'] as List<dynamic>?;

      if (type == 'Polygon' && coords != null && coords.isNotEmpty) {
        final ring = coords.first as List<dynamic>;
        _polygonPoints = ring.map((pt) {
          final p = pt as List<dynamic>;
          final lng = (p[0] as num).toDouble();
          final lat = (p[1] as num).toDouble();
          return LatLng(lat, lng);
        }).toList();

        if (_polygonPoints.isNotEmpty) {
          _center = _polygonPoints.first;
        }
      }
    } catch (_) {}
  }

  void _buildRoutePoints(List<ShiftRoute> rutas) {
    _routePoints.clear();
    _markers.clear();

    for (final ruta in rutas) {
      for (final pt in ruta.puntos) {
        final pos = LatLng(pt.lat, pt.lng);
        _routePoints.add(pos);

        Color markerColor = Colors.blue;
        IconData markerIcon = Icons.location_on;
        if (pt.tipo == 'inicio') {
          markerColor = Colors.green;
          markerIcon = Icons.play_circle_fill;
        } else if (pt.tipo == 'fin') {
          markerColor = Colors.red;
          markerIcon = Icons.flag;
        }

        _markers.add(
          Marker(
            point: pos,
            width: 36,
            height: 36,
            child: Icon(markerIcon, color: markerColor, size: 28),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 14.5,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.ecorutas.ecorutas',
              ),
              if (_polygonPoints.isNotEmpty)
                PolygonLayer(
                  polygons: [
                    Polygon(
                      points: _polygonPoints,
                      color: const Color(0xFF16A34A).withValues(alpha: 0.15),
                      borderColor: const Color(0xFF16A34A),
                      borderStrokeWidth: 2.5,
                    ),
                  ],
                ),
              if (_routePoints.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _routePoints,
                      color: Colors.blue.shade700,
                      strokeWidth: 4.0,
                    ),
                  ],
                ),
              MarkerLayer(markers: _markers),

              // Marcador dinámico del camión transmitiendo
              ValueListenableBuilder<Position?>(
                valueListenable: DriverLocationService.lastPositionNotifier,
                builder: (context, pos, _) {
                  if (pos == null) return const SizedBox.shrink();
                  return MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(pos.latitude, pos.longitude),
                        width: 48,
                        height: 48,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: Colors.black26, blurRadius: 6),
                            ],
                          ),
                          child: const Icon(
                            Icons.local_shipping,
                            color: Color(0xFF16A34A),
                            size: 32,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),

          // Información flotante superior
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorder, width: 1.2),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2)),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.map_outlined, color: AppTheme.principal),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _shift?.zona != null
                          ? 'Sector: ${_shift!.zona!.nombre}'
                          : 'Mapa de Recorrido Operativo',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.titulos),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.my_location, color: AppTheme.principal),
                    onPressed: () async {
                      try {
                        final pos = await Geolocator.getCurrentPosition();
                        _mapController.move(LatLng(pos.latitude, pos.longitude), 15.0);
                      } catch (_) {}
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
