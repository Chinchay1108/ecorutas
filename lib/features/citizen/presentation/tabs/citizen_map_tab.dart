import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/config/api_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/active_truck_model.dart';
import '../../../../data/models/shift_model.dart';
import '../../../../data/services/citizen_service.dart';

class CitizenMapTab extends StatefulWidget {
  final int? initialZoneId;

  const CitizenMapTab({super.key, this.initialZoneId});

  @override
  State<CitizenMapTab> createState() => _CitizenMapTabState();
}

class _CitizenMapTabState extends State<CitizenMapTab> {
  final MapController _mapController = MapController();

  List<ShiftZone> _zones = [];
  ShiftZone? _selectedZone;
  List<ActiveTruck> _activeTrucks = [];

  bool _isLoadingZones = true;
  bool _isDetectingGps = false;
  Timer? _truckPollingTimer;

  LatLng _mapCenter = const LatLng(-6.77137, -79.84088);
  List<LatLng> _polygonPoints = [];
  final List<LatLng> _routePoints = [];
  final List<Marker> _routeMarkers = [];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _truckPollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoadingZones = true);

    try {
      final zones = await CitizenService.getZones();
      _zones = zones;

      if (zones.isNotEmpty) {
        if (widget.initialZoneId != null) {
          _selectedZone = zones.firstWhere(
            (z) => z.id == widget.initialZoneId,
            orElse: () => zones.first,
          );
        } else {
          _selectedZone = zones.first;
        }
        _updateZoneGeometry(_selectedZone!);
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoadingZones = false);
    }

    _fetchActiveTrucks();
    _startTruckPolling();
  }

  void _startTruckPolling() {
    _truckPollingTimer?.cancel();
    _truckPollingTimer = Timer.periodic(
      const Duration(seconds: ApiConfig.citizenMapPollingIntervalSeconds),
      (_) => _fetchActiveTrucks(),
    );
  }

  Future<void> _fetchActiveTrucks() async {
    try {
      final trucks = await CitizenService.getActiveTrucks(
        zonaId: _selectedZone?.id,
      );
      if (mounted) {
        setState(() {
          _activeTrucks = trucks;
        });
      }
    } catch (_) {}
  }

  void _updateZoneGeometry(ShiftZone zone) {
    _polygonPoints.clear();
    _routePoints.clear();
    _routeMarkers.clear();

    if (zone.perimetroGeoJson != null && zone.perimetroGeoJson!.isNotEmpty) {
      try {
        final decoded = jsonDecode(zone.perimetroGeoJson!) as Map<String, dynamic>;
        final type = decoded['type'] as String?;
        final coords = decoded['coordinates'] as List<dynamic>?;

        if (type == 'Polygon' && coords != null && coords.isNotEmpty) {
          final ring = coords.first as List<dynamic>;
          _polygonPoints = ring.map((pt) {
            final p = pt as List<dynamic>;
            return LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble());
          }).toList();

          if (_polygonPoints.isNotEmpty) {
            _mapCenter = _polygonPoints.first;
            _mapController.move(_mapCenter, 14.5);
          }
        }
      } catch (_) {}
    }

    for (final ruta in zone.rutas) {
      for (final pt in ruta.puntos) {
        final pos = LatLng(pt.lat, pt.lng);
        _routePoints.add(pos);

        Color markerColor = Colors.blue;
        IconData markerIcon = Icons.location_on;
        if (pt.tipo == 'inicio') {
          markerColor = Colors.green;
          markerIcon = Icons.play_arrow;
        } else if (pt.tipo == 'fin') {
          markerColor = Colors.red;
          markerIcon = Icons.flag;
        }

        _routeMarkers.add(
          Marker(
            point: pos,
            width: 32,
            height: 32,
            child: Icon(markerIcon, color: markerColor, size: 24),
          ),
        );
      }
    }
  }

  Future<void> _detectZoneByGps() async {
    setState(() => _isDetectingGps = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Active el servicio de ubicacion GPS')),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      final position = await Geolocator.getCurrentPosition();
      final userLatLng = LatLng(position.latitude, position.longitude);

      final detected = await CitizenService.detectZone(position.latitude, position.longitude);
      if (detected != null && mounted) {
        final match = _zones.firstWhere(
          (z) => z.id == detected.zona.id,
          orElse: () => detected.zona,
        );

        setState(() {
          _selectedZone = match;
          _updateZoneGeometry(match);
        });

        _mapController.move(userLatLng, 15.0);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Zona detectada: ${match.nombre}'),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
        _fetchActiveTrucks();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo detectar la zona por GPS')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDetectingGps = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingZones) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _mapCenter,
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
                      color: const Color(0xFF16A34A).withValues(alpha: 0.18),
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
              MarkerLayer(markers: _routeMarkers),

              // Marcadores de Camiones Activos en Vivo
              MarkerLayer(
                markers: _activeTrucks.map((truck) {
                  return Marker(
                    point: LatLng(truck.lat, truck.lng),
                    width: 50,
                    height: 50,
                    child: GestureDetector(
                      onTap: () => _showTruckDetails(truck),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: const [
                            BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2)),
                          ],
                        ),
                        child: const Icon(
                          Icons.local_shipping,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),

          // Selector de Zona y Botón GPS Superior
          Positioned(
            top: 16,
            left: 14,
            right: 14,
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.cardBorder, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.location_city, color: AppTheme.principal),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<ShiftZone>(
                        isExpanded: true,
                        dropdownColor: AppTheme.cardBg,
                        value: _selectedZone,
                        items: _zones.map((z) {
                          return DropdownMenuItem<ShiftZone>(
                            value: z,
                            child: Text(
                              z.nombre,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppTheme.titulos,
                              ),
                            ),
                          );
                        }).toList(),
                        onChanged: (newZone) {
                          if (newZone != null) {
                            setState(() {
                              _selectedZone = newZone;
                              _updateZoneGeometry(newZone);
                            });
                            _fetchActiveTrucks();
                          }
                        },
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Detectar mi zona por GPS',
                    icon: _isDetectingGps
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTheme.principal,
                            ),
                          )
                        : const Icon(Icons.my_location, color: AppTheme.principal),
                    onPressed: _isDetectingGps ? null : _detectZoneByGps,
                  ),
                ],
              ),
            ),
          ),

          // Tarjeta Flotante Inferior de Camiones Activos
          Positioned(
            bottom: 16,
            left: 14,
            right: 14,
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.cardBorder, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(14.0),
              child: _activeTrucks.isEmpty
                  ? Row(
                      children: [
                        const Icon(Icons.info_outline, color: AppTheme.subtitulos),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'No hay camiones en recorrido en este momento para esta zona.',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.titulos,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.fondo,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.cardBorder),
                          ),
                          child: const Icon(Icons.local_shipping, color: AppTheme.principal),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Camión en ruta: ${_activeTrucks.first.vehiculoPlaca}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AppTheme.titulos,
                                ),
                              ),
                              Text(
                                'Turno ${_activeTrucks.first.turno} • ${_activeTrucks.first.actualizadaEn}',
                                style: const TextStyle(fontSize: 12, color: AppTheme.subtitulos),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          onPressed: () => _showTruckDetails(_activeTrucks.first),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.secundario,
                            foregroundColor: AppTheme.titulos,
                          ),
                          child: const Text('Detalles', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _showTruckDetails(ActiveTruck truck) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.principal.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.local_shipping, color: AppTheme.principal, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unidad ${truck.vehiculoPlaca}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.titulos,
                        ),
                      ),
                      Text(
                        truck.vehiculoModelo.isNotEmpty ? truck.vehiculoModelo : 'Camión Recolector',
                        style: const TextStyle(color: AppTheme.subtitulos),
                      ),
                    ],
                  ),
                ],
              ),
              const Divider(height: 24, color: AppTheme.cardBorder),
              ListTile(
                dense: true,
                leading: const Icon(Icons.location_on_outlined, color: AppTheme.principal),
                title: const Text('Zona de cobertura', style: TextStyle(color: AppTheme.subtitulos, fontSize: 13)),
                subtitle: Text(
                  truck.zonaNombre,
                  style: const TextStyle(color: AppTheme.titulos, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.schedule, color: AppTheme.principal),
                title: const Text('Turno actual', style: TextStyle(color: AppTheme.subtitulos, fontSize: 13)),
                subtitle: Text(
                  truck.turno,
                  style: const TextStyle(color: AppTheme.titulos, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.speed, color: AppTheme.principal),
                title: const Text('Velocidad aproximada', style: TextStyle(color: AppTheme.subtitulos, fontSize: 13)),
                subtitle: Text(
                  '${truck.velocidadKmh.toStringAsFixed(1)} km/h',
                  style: const TextStyle(color: AppTheme.titulos, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.update, color: AppTheme.subtitulos),
                title: const Text('Última señal GPS', style: TextStyle(color: AppTheme.subtitulos, fontSize: 13)),
                subtitle: Text(
                  truck.actualizadaEn,
                  style: const TextStyle(color: AppTheme.titulos, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
