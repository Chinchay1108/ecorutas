import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/api_config.dart';
import '../../../../core/services/location_access.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/truck_marker_helper.dart';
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
  GoogleMapController? _googleMapController;

  ShiftZone? _assignedZone;
  List<ActiveTruck> _activeTrucks = [];
  bool _isLoading = true;
  bool _hasLocationPermission = false;
  late final AppLifecycleListener _locationLifecycle;
  Timer? _truckPollingTimer;
  String _scheduleSubtitle = 'Consulta la pestaña Horarios para ver la programación';

  // Preferencias de alertas de proximidad
  bool _alertasActivas = true;
  double _radioAlertaMetros = 500; // 300m, 500m, 1000m, 2000m

  LatLng _mapCenter = const LatLng(-6.77137, -79.84088);
  LatLng? _citizenHomeLocation;

  final Set<Polygon> _polygons = {};
  final Set<Polyline> _polylines = {};
  final Set<Marker> _markers = {};
  BitmapDescriptor? _truckMarkerIcon = TruckMarkerHelper.cachedTruckIcon;
  BitmapDescriptor? _homeMarkerIcon = TruckMarkerHelper.cachedHomeIcon;

  @override
  void initState() {
    super.initState();
    _loadTruckMarkerIcon();
    _loadAlertSettings();
    _locationLifecycle = AppLifecycleListener(
      onResume: () => _checkLocationPermission(request: false),
    );
    _checkLocationPermission();
    _loadInitialData();
  }

  Future<void> _loadTruckMarkerIcon() async {
    try {
      await TruckMarkerHelper.preload();
      final icon = await TruckMarkerHelper.getTruckMarker();
      final homeIcon = await TruckMarkerHelper.getHomeMarker();
      if (mounted) {
        setState(() {
          _truckMarkerIcon = icon;
          _homeMarkerIcon = homeIcon;
          _updateMarkers();
        });
      }
    } catch (e) {
      debugPrint('Error cargando icono de camion en citizen: $e');
    }
  }

  @override
  void dispose() {
    _locationLifecycle.dispose();
    _truckPollingTimer?.cancel();
    _googleMapController?.dispose();
    super.dispose();
  }

  Future<void> _loadAlertSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _alertasActivas = prefs.getBool('citizen_alertas_activas') ?? true;
      _radioAlertaMetros = prefs.getDouble('citizen_radio_alerta_m') ?? 500;
    });
  }

  Future<void> _saveAlertSettings(bool activas, double radioMetros) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('citizen_alertas_activas', activas);
    await prefs.setDouble('citizen_radio_alerta_m', radioMetros);
    setState(() {
      _alertasActivas = activas;
      _radioAlertaMetros = radioMetros;
    });
  }

  Future<void> _checkLocationPermission({bool request = true}) async {
    final savedLat = SessionStorage.userLat;
    final savedLng = SessionStorage.userLng;
    if (savedLat != null && savedLng != null) {
      if (mounted) {
        setState(() {
          _citizenHomeLocation = LatLng(savedLat, savedLng);
          _updateMarkers();
        });
      }
    }

    try {
      final access = await LocationAccess.check(request: request);
      if (!mounted) return;
      final hasPermission = access == LocationAccess.granted;
      setState(() => _hasLocationPermission = hasPermission);
      if (!hasPermission || _citizenHomeLocation != null) return;

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationAccess.positionSettings,
      );
      if (!mounted || !_hasLocationPermission || _citizenHomeLocation != null) return;
      setState(() {
        _citizenHomeLocation = LatLng(pos.latitude, pos.longitude);
        _updateMarkers();
      });
    } catch (_) {}
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);

    try {
      final zones = await CitizenService.getZones().catchError((_) => <ShiftZone>[]);

      if (zones.isNotEmpty) {
        final user = SessionStorage.user;
        final userZoneId = user?['zona_id'] as int? ?? widget.initialZoneId;

        if (userZoneId != null) {
          _assignedZone = zones.firstWhere((z) => z.id == userZoneId, orElse: () => zones.first);
        } else {
          _assignedZone = zones.first;
        }

        _buildZoneGeometry(_assignedZone!);
        NotificationService.registerFcmToken(zonaId: _assignedZone!.id);

        try {
          final schedules = await CitizenService.getSchedules();
          final sched = schedules.where((s) => s.zonaId == _assignedZone?.id).firstOrNull;
          if (sched != null) {
            if (sched.tieneServicioHoy && sched.turnos.isNotEmpty) {
              final t = sched.turnos.first;
              final ini = t.horaInicio.split(':').take(2).join(':');
              final fin = t.horaFin.split(':').take(2).join(':');
              _scheduleSubtitle = 'Servicio programado hoy: $ini – $fin';
            } else {
              _scheduleSubtitle = 'Estado hoy: ${sched.estadoHoy}';
            }
          }
        } catch (_) {}
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoading = false);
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
      var trucks = await CitizenService.getActiveTrucks(
        zonaId: _assignedZone?.id,
      ).catchError((err) {
        debugPrint('Error getActiveTrucks zona ${_assignedZone?.id}: $err');
        return <ActiveTruck>[];
      });

      // Si no hay camiones en la zona asignada, buscar en general para no ocultar unidades activas en pruebas
      if (trucks.isEmpty && _assignedZone != null) {
        trucks = await CitizenService.getActiveTrucks().catchError((err) {
          debugPrint('Error getActiveTrucks general: $err');
          return <ActiveTruck>[];
        });
      }

      if (mounted) {
        setState(() {
          _activeTrucks = trucks;
          _updateMarkers();
        });
        _evaluateProximityAlert();
      }
    } catch (e) {
      debugPrint('Excepción en _fetchActiveTrucks: $e');
    }
  }

  void _buildZoneGeometry(ShiftZone zone) {
    _polygons.clear();
    _polylines.clear();

    final List<LatLng> polygonCoords = [];

    if (zone.perimetroGeoJson != null && zone.perimetroGeoJson!.isNotEmpty) {
      try {
        final decoded = jsonDecode(zone.perimetroGeoJson!) as Map<String, dynamic>;
        final type = decoded['type'] as String?;
        final coords = decoded['coordinates'] as List<dynamic>?;

        if (type == 'Polygon' && coords != null && coords.isNotEmpty) {
          final ring = coords.first as List<dynamic>;
          for (final pt in ring) {
            final p = pt as List<dynamic>;
            polygonCoords.add(LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()));
          }
        }
      } catch (_) {}
    }

    if (polygonCoords.isEmpty) {
      // Coordenadas perimétricas de fallback Chiclayo Norte
      polygonCoords.addAll(const [
        LatLng(-6.7650, -79.8520),
        LatLng(-6.7580, -79.8450),
        LatLng(-6.7620, -79.8320),
        LatLng(-6.7720, -79.8360),
        LatLng(-6.7750, -79.8480),
      ]);
    }

    _polygons.add(
      Polygon(
        polygonId: PolygonId('zona_${zone.id}'),
        points: polygonCoords,
        strokeColor: AppColors.primary,
        strokeWidth: 2,
        fillColor: AppColors.primary.withValues(alpha: 0.15),
      ),
    );

    final List<LatLng> linePoints = [];
    final List<LatLng> decodedRoutePoints = [];

    for (final ruta in zone.rutas) {
      if (ruta.polyline != null && ruta.polyline!.trim().isNotEmpty) {
        final decoded = ShiftRoute.decodePolyline(ruta.polyline!);
        if (decoded.isNotEmpty) {
          decodedRoutePoints.addAll(decoded.map((p) => LatLng(p['lat']!, p['lng']!)));
        }
      }
      for (final pt in ruta.puntos) {
        linePoints.add(LatLng(pt.lat, pt.lng));
      }
    }

    if (decodedRoutePoints.isNotEmpty) {
      _polylines.add(
        Polyline(
          polylineId: PolylineId('ruta_${zone.id}'),
          points: decodedRoutePoints,
          color: AppColors.primaryDark,
          width: 4,
        ),
      );
    } else if (linePoints.isNotEmpty) {
      _polylines.add(
        Polyline(
          polylineId: PolylineId('ruta_${zone.id}'),
          points: linePoints,
          color: AppColors.primaryDark,
          width: 4,
        ),
      );

      // Consultar trazado exacto por calles vía OSRM
      if (linePoints.length >= 2) {
        _fetchStreetPolyline(zone.id, linePoints);
      }
    }

    if (polygonCoords.isNotEmpty) {
      _mapCenter = polygonCoords.first;
      _googleMapController?.animateCamera(
        CameraUpdate.newLatLngZoom(_mapCenter, 14.5),
      );
    }
  }

  Future<void> _fetchStreetPolyline(int zoneId, List<LatLng> waypoints) async {
    try {
      final coordsStr = waypoints.map((p) => '${p.longitude},${p.latitude}').join(';');
      final url = Uri.parse('https://router.project-osrm.org/route/v1/driving/$coordsStr?overview=full&geometries=geojson');
      final res = await http.get(url).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (data['code'] == 'Ok' && data['routes'] is List && (data['routes'] as List).isNotEmpty) {
          final coordinates = data['routes'][0]['geometry']['coordinates'] as List<dynamic>?;
          if (coordinates != null && coordinates.isNotEmpty) {
            final streetPoints = coordinates.map((c) {
              final list = c as List<dynamic>;
              return LatLng((list[1] as num).toDouble(), (list[0] as num).toDouble());
            }).toList();

            if (mounted) {
              setState(() {
                _polylines.removeWhere((p) => p.polylineId.value == 'ruta_$zoneId');
                _polylines.add(
                  Polyline(
                    polylineId: PolylineId('ruta_$zoneId'),
                    points: streetPoints,
                    color: AppColors.primaryDark,
                    width: 4,
                  ),
                );
              });
            }
          }
        }
      }
    } catch (_) {}
  }

  void _updateMarkers() {
    _markers.clear();

    // 1. Marcador de domicilio del ciudadano
    final refPoint = _citizenHomeLocation ?? _mapCenter;
    final homeIcon = _homeMarkerIcon ??
        TruckMarkerHelper.cachedHomeIcon ??
        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
    _markers.add(
      Marker(
        markerId: MarkerId(_homeMarkerIcon != null ? 'mi_domicilio_custom' : 'mi_domicilio'),
        position: refPoint,
        anchor: const Offset(0.5, 0.5),
        zIndex: 10,
        icon: homeIcon,
        infoWindow: const InfoWindow(
          title: 'Mi Domicilio',
          snippet: 'Punto de referencia para alerta de recojo',
        ),
      ),
    );

    // 2. Marcadores de camiones activos (diseño camioncito de basura EcoRutas)
    final truckIcon = _truckMarkerIcon ??
        TruckMarkerHelper.cachedTruckIcon ??
        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
    final isCustomTruck = (_truckMarkerIcon ?? TruckMarkerHelper.cachedTruckIcon) != null;
    for (final truck in _activeTrucks) {
      _markers.add(
        Marker(
          markerId: MarkerId(
            isCustomTruck
                ? 'camion_custom_${truck.programacionDetalleId}'
                : 'camion_${truck.programacionDetalleId}',
          ),
          position: LatLng(truck.lat, truck.lng),
          anchor: const Offset(0.5, 0.5),
          zIndex: 100,
          icon: truckIcon,
          infoWindow: InfoWindow(
            title: 'Unidad ${truck.vehiculoPlaca}',
            snippet: '${truck.velocidadKmh.toStringAsFixed(1)} km/h · ${truck.actualizadaEn}',
          ),
          onTap: () => _showTruckDetails(truck),
        ),
      );
    }
  }

  double? _calculateDistanceToNearestTruck() {
    if (_activeTrucks.isEmpty) return null;
    final home = _citizenHomeLocation ?? _mapCenter;
    double minDistance = double.infinity;

    for (final t in _activeTrucks) {
      final d = Geolocator.distanceBetween(home.latitude, home.longitude, t.lat, t.lng);
      if (d < minDistance) {
        minDistance = d;
      }
    }
    return minDistance;
  }

  void _evaluateProximityAlert() {
    if (!_alertasActivas) return;
    final dist = _calculateDistanceToNearestTruck();
    if (dist != null && dist <= _radioAlertaMetros) {
      final distText = dist < 1000 ? '${dist.round()} metros' : '${(dist / 1000).toStringAsFixed(1)} km';
      NotificationService.showProximityAlert(
        title: '¡El camión recolector está cerca!',
        body: 'La unidad se encuentra a $distText de tu domicilio en ${_assignedZone?.nombre ?? 'tu zona'}. Prepara tus residuos.',
      );
    }
  }

  void _showSettingsModal() {
    bool tempActivas = _alertasActivas;
    double tempRadio = _radioAlertaMetros;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Ajustes de Alertas de Proximidad',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Recibir aviso al teléfono',
                      style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      'Sonido y notificación en la barra superior cuando el camión esté cerca.',
                      style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                    activeThumbColor: AppColors.primary,
                    value: tempActivas,
                    onChanged: (val) {
                      setModalState(() => tempActivas = val);
                    },
                  ),
                  const Divider(height: 20),
                  Text(
                    'Distancia de aviso anticipado:',
                    style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      {'m': 300.0, 'label': '300 m (~3 min)'},
                      {'m': 500.0, 'label': '500 m (~5 min)'},
                      {'m': 1000.0, 'label': '1.0 km (~10 min)'},
                      {'m': 2000.0, 'label': '2.0 km (~18 min)'},
                    ].map((opt) {
                      final m = opt['m'] as double;
                      final isSelected = tempRadio == m;
                      return ChoiceChip(
                        label: Text(opt['label'] as String,
                            style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold)),
                        selected: isSelected,
                        selectedColor: AppColors.accent,
                        labelStyle: TextStyle(color: isSelected ? AppColors.accentText : AppColors.textSecondary),
                        onSelected: (val) {
                          if (val) setModalState(() => tempRadio = m);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () {
                        _saveAlertSettings(tempActivas, tempRadio);
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Configuración de alertas guardada', style: GoogleFonts.poppins()),
                            backgroundColor: AppColors.primary,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text('Guardar Preferencias', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showTruckDetails(ActiveTruck truck) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.local_shipping_rounded, color: AppColors.primaryDark, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Unidad ${truck.vehiculoPlaca}',
                          style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.title),
                        ),
                        Text(
                          truck.vehiculoModelo.isNotEmpty ? truck.vehiculoModelo : 'Camión Recolector Compactador',
                          style: GoogleFonts.poppins(fontSize: 12, color: AppColors.subtitle),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24, color: AppColors.border),
              _buildDetailRow(Icons.location_on_outlined, 'Sector de Cobertura', truck.zonaNombre),
              _buildDetailRow(Icons.schedule_rounded, 'Turno de Operación', truck.turno),
              _buildDetailRow(Icons.speed_rounded, 'Velocidad Promedio', '${truck.velocidadKmh.toStringAsFixed(1)} km/h'),
              _buildDetailRow(Icons.update_rounded, 'Última Señal GPS', truck.actualizadaEn),
              if (truck.conductorNombre.isNotEmpty)
                _buildDetailRow(Icons.airline_seat_recline_normal_rounded, 'Conductor a Cargo', truck.conductorNombre),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label, style: GoogleFonts.poppins(fontSize: 12, color: AppColors.subtitle)),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.title),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    final user = SessionStorage.user;
    final userAddress = user?['direccion']?.toString() ?? 'Chiclayo Centro';
    final nearestDist = _calculateDistanceToNearestTruck();
    final isWithinAlertRange = nearestDist != null && nearestDist <= _radioAlertaMetros;

    return Scaffold(
      body: Stack(
        children: [
          // 1. Google Maps Nativo
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _mapCenter,
              zoom: 14.5,
            ),
            onMapCreated: (ctrl) => _googleMapController = ctrl,
            myLocationEnabled: _hasLocationPermission,
            myLocationButtonEnabled: false,
            compassEnabled: true,
            zoomControlsEnabled: false,
            polygons: _polygons,
            polylines: _polylines,
            markers: Set<Marker>.of(_markers),
          ),

          // 2. Banner de Cabecera: Sector Asignado y Domicilio
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.secondaryBorder, width: 1.2),
                boxShadow: AppStyles.cardShadow,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.home_work_rounded, color: AppColors.primaryDark, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sector: ${_assignedZone?.nombre ?? "Mi Zona"}',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: AppColors.title,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          userAddress,
                          style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.subtitle),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Ajustes de Alertas de Proximidad',
                    icon: Icon(
                      _alertasActivas ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
                      color: _alertasActivas ? AppColors.primary : AppColors.subtitle,
                      size: 22,
                    ),
                    onPressed: _showSettingsModal,
                  ),
                ],
              ),
            ),
          ),

          // 3. Banner de Alerta de Proximidad (Si el camión está cerca)
          if (isWithinAlertRange)
            Positioned(
              top: 80,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF59E0B)),
                  boxShadow: AppStyles.cardShadow,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309), size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '¡Camión a ${nearestDist < 1000 ? "${nearestDist.round()} m" : "${(nearestDist / 1000).toStringAsFixed(1)} km"}! Prepara tus residuos.',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF78350F),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 4. Tarjeta Inferior de Estado del Recorrido
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
                boxShadow: AppStyles.cardShadow,
              ),
              padding: const EdgeInsets.all(14),
              child: _activeTrucks.isEmpty
                  ? Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.secondaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.info_outline_rounded, color: AppColors.primaryDark, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Sin recojo en curso para tu sector',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppColors.title,
                                ),
                              ),
                              Text(
                                _scheduleSubtitle,
                                style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.subtitle),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: const BoxDecoration(
                            color: Color(0xFFDCFCE7),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.local_shipping_rounded, color: Color(0xFF166534), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Camión en ruta: ${_activeTrucks.first.vehiculoPlaca}',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                  color: AppColors.title,
                                ),
                              ),
                              Text(
                                nearestDist != null
                                    ? 'A ${nearestDist < 1000 ? "${nearestDist.round()} m" : "${(nearestDist / 1000).toStringAsFixed(1)} km"} de tu domicilio'
                                    : 'Recorriendo tu sector en vivo',
                                style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.subtitle),
                              ),
                            ],
                          ),
                        ),
                        FilledButton(
                          onPressed: () => _showTruckDetails(_activeTrucks.first),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            'Detalles',
                            style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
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
