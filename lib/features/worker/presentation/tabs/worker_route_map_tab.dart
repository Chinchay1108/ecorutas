import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/widgets/eco_incident_dialog.dart';
import '../../../../core/widgets/truck_marker_helper.dart';
import '../../../../data/models/active_truck_model.dart';
import '../../../../data/models/shift_model.dart';
import '../../../../data/models/worker_incident_model.dart';
import '../../../../data/services/citizen_service.dart';
import '../../../../data/services/driver_location_service.dart';
import '../../../../data/services/worker_incident_service.dart';
import '../../../../data/services/worker_service.dart';
import '../screens/worker_route_audit_screen.dart';

class WorkerRouteMapTab extends StatefulWidget {
  const WorkerRouteMapTab({super.key});

  @override
  State<WorkerRouteMapTab> createState() => _WorkerRouteMapTabState();
}

class _WorkerRouteMapTabState extends State<WorkerRouteMapTab> {
  GoogleMapController? _googleMapController;
  ShiftAssignment? _shift;
  bool _isLoading = true;
  bool _hasLocationPermission = false;
  int _viewMode = 0; // 0 = Mapa Google, 1 = Tramos de Ruta (App.tsx)
  int? _openSegmentIndex;

  // Centro por defecto: Chiclayo, Lambayeque
  LatLng _center = const LatLng(-6.77137, -79.84088);

  final Set<Polygon> _polygons = {};
  final Set<Polyline> _polylines = {};
  final Set<Marker> _markers = {};

  // Lista de tramos de calle (inicia vacía en producción y se alimenta de la ruta real)
  final List<Map<String, dynamic>> _segments = [];

  Timer? _truckPollingTimer;
  LatLng? _serverTruckPosition;
  double? _serverTruckHeading;
  BitmapDescriptor? _truckMarkerIcon;

  @override
  void initState() {
    super.initState();
    _loadTruckMarkerIcon();
    DriverLocationService.lastPositionNotifier.addListener(_onPositionChanged);
    _loadShiftAndPrepareMap();
    _startTruckPolling();
  }

  Future<void> _loadTruckMarkerIcon() async {
    try {
      final icon = await TruckMarkerHelper.getTruckMarker();
      if (mounted) setState(() => _truckMarkerIcon = icon);
    } catch (e) {
      debugPrint('Error cargando icono de camion en worker: $e');
    }
  }

  @override
  void dispose() {
    DriverLocationService.lastPositionNotifier.removeListener(_onPositionChanged);
    _truckPollingTimer?.cancel();
    super.dispose();
  }

  void _onPositionChanged() {
    if (mounted) setState(() {});
  }

  void _startTruckPolling() {
    _truckPollingTimer?.cancel();
    _truckPollingTimer = Timer.periodic(const Duration(seconds: 4), (_) => _pollTruckPosition());
  }

  Future<void> _pollTruckPosition() async {
    if (!mounted) return;
    try {
      final trucks = await CitizenService.getActiveTrucks(zonaId: _shift?.zona?.id).catchError((_) => <ActiveTruck>[]);
      final matching = trucks.where((t) => _shift?.detalleId != null && t.programacionDetalleId == _shift!.detalleId).firstOrNull
          ?? (trucks.isNotEmpty ? trucks.first : null);
      if (matching != null && mounted) {
        setState(() {
          _serverTruckPosition = LatLng(matching.lat, matching.lng);
          _serverTruckHeading = matching.rumbo;
        });
      }
    } catch (_) {}
  }

  LatLng? _getEffectiveTruckPosition() {
    final local = DriverLocationService.lastPositionNotifier.value;
    if (local != null) {
      return LatLng(local.latitude, local.longitude);
    }
    return _serverTruckPosition;
  }

  double _getEffectiveTruckHeading() {
    final local = DriverLocationService.lastPositionNotifier.value;
    if (local != null) {
      return local.heading.isNaN || local.heading < 0 ? 0.0 : local.heading;
    }
    return _serverTruckHeading ?? 0.0;
  }

  Future<void> _loadShiftAndPrepareMap() async {
    setState(() => _isLoading = true);

    try {
      _hasLocationPermission = await DriverLocationService.checkAndRequestPermission();
    } catch (_) {}

    try {
      final shift = await WorkerService.getShiftToday();
      _shift = shift;

      if (shift.zona != null) {
        _parsePolygon(shift.zona!.perimetroGeoJson);
        await _buildRoutePoints(shift.zona!.rutas);
      }
    } catch (_) {}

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
        final polyPoints = ring.map((pt) {
          final p = pt as List<dynamic>;
          final lng = (p[0] as num).toDouble();
          final lat = (p[1] as num).toDouble();
          return LatLng(lat, lng);
        }).toList();

        if (polyPoints.isNotEmpty) {
          _center = polyPoints.first;
          _polygons.clear();
          _polygons.add(
            Polygon(
              polygonId: const PolygonId('zona_perimetro'),
              points: polyPoints,
              strokeColor: AppColors.primary,
              strokeWidth: 3,
              fillColor: AppColors.primary.withValues(alpha: 0.18),
            ),
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _buildRoutePoints(List<ShiftRoute> rutas) async {
    _polylines.clear();
    _markers.clear();
    _segments.clear();

    final List<LatLng> waypoints = [];
    final List<LatLng> decodedRoutePoints = [];

    for (final ruta in rutas) {
      if (ruta.polyline != null && ruta.polyline!.trim().isNotEmpty) {
        final decoded = ShiftRoute.decodePolyline(ruta.polyline!);
        if (decoded.isNotEmpty) {
          decodedRoutePoints.addAll(decoded.map((p) => LatLng(p['lat']!, p['lng']!)));
        }
      }

      for (final pt in ruta.puntos) {
        final pos = LatLng(pt.lat, pt.lng);
        waypoints.add(pos);

        BitmapDescriptor markerIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
        if (pt.tipo == 'inicio') {
          markerIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
        } else if (pt.tipo == 'fin') {
          markerIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed);
        }

        _markers.add(
          Marker(
            markerId: MarkerId('pt_${pt.id}'),
            position: pos,
            icon: markerIcon,
            infoWindow: InfoWindow(
              title: pt.tipo == 'inicio'
                  ? 'Inicio de Ruta'
                  : pt.tipo == 'fin'
                      ? 'Fin de Ruta'
                      : 'Punto de Paso',
              snippet: pt.direccion.isNotEmpty ? pt.direccion : 'Punto #${pt.orden}',
            ),
          ),
        );
      }
    }

    if (waypoints.isEmpty && decodedRoutePoints.isEmpty) return;

    // Inicialmente trazamos usando polyline decodificada del servidor o waypoints
    List<LatLng> streetPath = decodedRoutePoints.isNotEmpty ? decodedRoutePoints : List.from(waypoints);

    // Consultar el trazado exacto por calles vía OSRM solo si no vino polyline de la BD
    if (decodedRoutePoints.isEmpty && waypoints.length >= 2) {
      try {
        final coordsStr = waypoints.map((p) => '${p.longitude},${p.latitude}').join(';');
        final url = Uri.parse('https://router.project-osrm.org/route/v1/driving/$coordsStr?overview=full&geometries=geojson&steps=true');
        final response = await http.get(url).timeout(const Duration(seconds: 5));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          if (data['code'] == 'Ok' && data['routes'] is List && (data['routes'] as List).isNotEmpty) {
            final route = data['routes'][0] as Map<String, dynamic>;
            final geometry = route['geometry'] as Map<String, dynamic>?;
            final coordinates = geometry?['coordinates'] as List<dynamic>?;

            if (coordinates != null && coordinates.isNotEmpty) {
              streetPath = coordinates.map((c) {
                final list = c as List<dynamic>;
                return LatLng((list[1] as num).toDouble(), (list[0] as num).toDouble());
              }).toList();
            }

            // Alimentar tramos reales de calles y avenidas
            final legs = route['legs'] as List<dynamic>?;
            if (legs != null) {
              for (final leg in legs) {
                final steps = (leg as Map<String, dynamic>)['steps'] as List<dynamic>?;
                if (steps != null) {
                  for (final step in steps) {
                    final s = step as Map<String, dynamic>;
                    final name = (s['name'] as String?)?.trim();
                    final distanceM = (s['distance'] as num?)?.round() ?? 0;
                    if (name != null && name.isNotEmpty && distanceM > 10) {
                      _segments.add({
                        'name': name,
                        'distance': '$distanceM m',
                        'status': 'pending',
                        'issue': null,
                      });
                    }
                  }
                }
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Trazado OSRM fallback a línea de waypoints: $e');
      }
    }

    // Fallback de tramos si no se obtuvieron nombres de calles
    if (_segments.isEmpty) {
      for (final ruta in rutas) {
        for (final pt in ruta.puntos) {
          _segments.add({
            'name': pt.direccion.isNotEmpty ? pt.direccion : 'Tramo Punto #${pt.orden}',
            'distance': 'Punto #${pt.orden}',
            'status': 'pending',
            'issue': null,
          });
        }
      }
    }

    if (mounted) {
      setState(() {
        _polylines.clear();
        _polylines.add(
          Polyline(
            polylineId: const PolylineId('ruta_activa'),
            points: streetPath,
            color: AppColors.primaryDark,
            width: 5,
          ),
        );
      });
    }
  }

  void _updateSegmentStatus(int index, String newStatus) {
    setState(() {
      _segments[index]['status'] = newStatus;
      if (newStatus != 'blocked') {
        _segments[index]['issue'] = null;
      } else if (_segments[index]['issue'] == null) {
        _segments[index]['issue'] = 'Bloqueada por el trabajador';
      }
    });
  }

  void _showEmergencyConfirmDialog() {
    String selectedReason = 'Accidente de tránsito';
    final List<String> reasons = [
      'Accidente de tránsito',
      'Falla mecánica grave',
      'Agresión / Peligro inminente',
      'Emergencia médica',
      'Incendio o derrame',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFFEE2E2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.warning_rounded, color: Color(0xFFDC2626), size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ALERTA DE EMERGENCIA',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: const Color(0xFF991B1B),
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Se enviará un aviso crítico inmediato a la central y al supervisor con tu ubicación GPS en vivo.',
                style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.title, height: 1.4),
              ),
              const SizedBox(height: 12),
              Text(
                'Tipo de emergencia:',
                style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.subtitle),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.secondaryLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.secondaryBorder),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedReason,
                    isExpanded: true,
                    items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: GoogleFonts.poppins(fontSize: 12.5)))).toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedReason = val);
                    },
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancelar', style: GoogleFonts.poppins(color: AppColors.subtitle)),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                _dispatchEmergencyAlert(selectedReason);
              },
              icon: const Icon(Icons.emergency_rounded, color: Colors.white, size: 18),
              label: Text('Emitir Alerta SOS', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _dispatchEmergencyAlert(String reason) {
    final incident = WorkerIncident(
      id: DateTime.now().millisecondsSinceEpoch,
      author: 'Carlos Ruiz',
      text: 'ALERTA SOS EMITIDA: $reason. Cuadrilla requiere asistencia inmediata de la central.',
      time: 'Hace un momento',
      type: 'worker',
      tag: 'Emergencia',
      route: 'Ubicación en vivo',
      photo: false,
      status: 'nuevo',
      critical: true,
      resolved: false,
    );

    WorkerIncidentService.addIncident(incident);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '🚨 Alerta SOS enviada a central: $reason',
          style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFFDC2626),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Future<void> _openAuditScreen() async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => WorkerRouteAuditScreen(
          initialSegments: _segments,
          onCompleted: () {
            setState(() {
              for (final s in _segments) {
                if (s['status'] != 'blocked') s['status'] = 'done';
              }
            });
          },
        ),
      ),
    );

    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Auditoría y cierre de recorrido registrados.',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    final doneCount = _segments.where((s) => s['status'] == 'done').length;
    final blockedCount = _segments.where((s) => s['status'] == 'blocked').length;
    final totalCount = _segments.length;
    final progressPercent = totalCount > 0 ? (doneCount / totalCount) : 0.0;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Selector Superior de Modo: [Mapa Google] vs [Tramos de Ruta] (App.tsx)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.secondaryBorder, width: 1.2),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _viewMode = 0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _viewMode == 0 ? AppColors.primaryDark : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.map_outlined,
                                size: 16,
                                color: _viewMode == 0 ? Colors.white : AppColors.subtitle,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Mapa Google',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _viewMode == 0 ? Colors.white : AppColors.subtitle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _viewMode = 1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _viewMode == 1 ? AppColors.primaryDark : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.alt_route_rounded,
                                size: 16,
                                color: _viewMode == 1 ? Colors.white : AppColors.subtitle,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Tramos ($doneCount/$totalCount)',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _viewMode == 1 ? Colors.white : AppColors.subtitle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Contenido dinámico según el modo seleccionado
            Expanded(
              child: _viewMode == 0 ? _buildGoogleMapView() : _buildSegmentsListView(doneCount, blockedCount, totalCount, progressPercent),
            ),
          ],
        ),
      ),
    );
  }

  // Vista 1: Mapa Nativo de Google Maps con capas de zona, polilínea y marcador de camión en vivo
  Widget _buildGoogleMapView() {
    return Stack(
      children: [
        // Widget nativo de Google Maps
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: _center,
            zoom: 14.5,
          ),
          onMapCreated: (controller) => _googleMapController = controller,
          myLocationEnabled: _hasLocationPermission,
          myLocationButtonEnabled: false,
          compassEnabled: true,
          zoomControlsEnabled: false,
          polygons: _polygons,
          polylines: _polylines,
          markers: {
            ..._markers,
            // Marcador dinámico del camión en tiempo real (diseño camioncito de basura EcoRutas)
            if (_getEffectiveTruckPosition() != null)
              Marker(
                markerId: const MarkerId('camion_en_vivo'),
                position: _getEffectiveTruckPosition()!,
                anchor: const Offset(0.5, 0.5),
                icon: _truckMarkerIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
                infoWindow: InfoWindow(
                  title: 'Camión EcoRutas en Vivo',
                  snippet: _shift?.vehiculo != null ? 'Unidad ${_shift!.vehiculo!['placa'] ?? ''}' : 'En recorrido',
                ),
              ),
          },
        ),

        // Barra Flotante Superior: Zona y botón centrar GPS
        Positioned(
          top: 12,
          left: 16,
          right: 16,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.secondaryBorder, width: 1.2),
              boxShadow: AppStyles.cardShadow,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.location_city_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _shift?.zona != null ? 'Sector: ${_shift!.zona!.nombre}' : 'Sector Chiclayo Norte',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.title),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.my_location_rounded, color: AppColors.primary, size: 20),
                  onPressed: () async {
                    try {
                      final pos = await Geolocator.getCurrentPosition();
                      _googleMapController?.animateCamera(
                        CameraUpdate.newLatLngZoom(LatLng(pos.latitude, pos.longitude), 16.0),
                      );
                    } catch (_) {}
                  },
                ),
              ],
            ),
          ),
        ),

        // Botón SOS de Emergencia Flotante Superior Derecho
        Positioned(
          top: 68,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'sos_fab',
            onPressed: _showEmergencyConfirmDialog,
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            elevation: 4,
            child: const Icon(Icons.emergency_rounded, size: 22),
          ),
        ),

        // Botones Inferiores Flotantes: Reportar Novedad + Finalizar Recorrido
        Positioned(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          left: 16,
          right: 16,
          child: ValueListenableBuilder<String>(
            valueListenable: WorkerService.shiftStatusNotifier,
            builder: (context, shiftStatus, _) {
              final isEnCurso = shiftStatus == 'En Curso' || DriverLocationService.isTransmitting;
              final isPendiente = !isEnCurso && shiftStatus != 'Finalizado';
              final isDriver = SessionStorage.isDriver;

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Botón 1: Reportar Novedad en Ruta (Solo si el recorrido ya inició)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: isEnCurso
                          ? () => EcoIncidentDialog.show(context, autoCaptureGps: true)
                          : () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isPendiente
                                        ? '⚠️ El reporte de novedades en ruta se habilita una vez que el conductor inicie el recorrido.'
                                        : 'El recorrido ya ha concluido por hoy.',
                                    style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w500),
                                  ),
                                  backgroundColor: isPendiente ? const Color(0xFFD97706) : AppColors.primaryDark,
                                  duration: const Duration(seconds: 3),
                                ),
                              );
                            },
                      icon: Icon(
                        Icons.warning_amber_rounded,
                        color: isEnCurso ? Colors.white : const Color(0xFF94A3B8),
                        size: 20,
                      ),
                      label: Text(
                        isEnCurso
                            ? 'Reportar Novedad en Ruta'
                            : isPendiente
                                ? 'Reportar Novedad (Requiere Recorrido Iniciado)'
                                : 'Recorrido Finalizado',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isEnCurso ? Colors.white : const Color(0xFF64748B),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: isEnCurso ? const Color(0xFFEA580C) : const Color(0xFFE2E8F0),
                        foregroundColor: isEnCurso ? Colors.white : const Color(0xFF64748B),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: isEnCurso ? 3 : 0,
                      ),
                    ),
                  ),

                  // Botón 2: Finalizar Recorrido y Abrir Auditoría (Solo si está en curso y es conductor)
                  if (isEnCurso) ...[
                    const SizedBox(height: 8),
                    if (isDriver)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _openAuditScreen,
                          icon: const Icon(Icons.fact_check_rounded, color: Colors.white, size: 20),
                          label: Text(
                            'Finalizar Recorrido / Auditoría',
                            style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryDark,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 3,
                          ),
                        ),
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.secondaryBorder),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Recorrido en Curso · Conductor a cargo',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  // Vista 2: Tramos Interactivos de Ruta (App.tsx Figma Make WorkerRoute)
  Widget _buildSegmentsListView(int done, int blocked, int total, double progress) {
    const statusOptions = [
      {'key': 'pending', 'label': 'Pendiente', 'color': Color(0xFF7A7A5C)},
      {'key': 'in-progress', 'label': 'En curso', 'color': Color(0xFFF59E0B)},
      {'key': 'done', 'label': 'Completada', 'color': Color(0xFF3F5629)},
      {'key': 'blocked', 'label': 'Bloqueada', 'color': Color(0xFFEA580C)},
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 6, 16, MediaQuery.of(context).padding.bottom + 20),
      children: [
        // 3 Tarjetas de Resumen (Total km, Completadas, Bloqueadas)
        Row(
          children: [
            Expanded(
              child: _buildMetricCard('Total km', '5.3 km', AppColors.primaryDark),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMetricCard('Completadas', '$done/$total', AppColors.primaryDark),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMetricCard('Bloqueadas', '$blocked', const Color(0xFFEA580C)),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Barra de Progreso del Perímetro
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.secondaryBorder, width: 1.5),
            boxShadow: AppStyles.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Progreso del perímetro', style: GoogleFonts.poppins(fontSize: 12, color: AppColors.subtitle)),
                  Text('${(progress * 100).round()}%', style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: AppColors.secondaryLight,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Text(
          'Toca una calle para actualizar su estado de recolección',
          style: GoogleFonts.poppins(fontSize: 12, color: AppColors.subtitle),
        ),
        const SizedBox(height: 8),

        // Lista de Calles / Tramos con acordeón expandible
        if (_segments.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.secondaryBorder),
            ),
            child: Center(
              child: Text(
                'Sin tramos cargados para la ruta actual.',
                style: GoogleFonts.poppins(color: AppColors.subtitle, fontSize: 13),
              ),
            ),
          )
        else
          ...List.generate(_segments.length, (index) {
          final seg = _segments[index];
          final status = seg['status'] as String;
          final issue = seg['issue'] as String?;
          final isOpen = _openSegmentIndex == index;
          final isBlocked = status == 'blocked';

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: isBlocked ? const Color(0xFFFFF7ED) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isBlocked ? const Color(0xFFFED7AA) : AppColors.secondaryBorder,
                width: 1.5,
              ),
              boxShadow: AppStyles.cardShadow,
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () {
                    setState(() {
                      _openSegmentIndex = isOpen ? null : index;
                    });
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        // Icono de estado
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: status == 'done'
                                ? AppColors.secondaryBorder
                                : isBlocked
                                    ? const Color(0xFFFED7AA)
                                    : status == 'in-progress'
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            status == 'done'
                                ? Icons.check_circle_rounded
                                : isBlocked
                                    ? Icons.warning_rounded
                                    : status == 'in-progress'
                                        ? Icons.local_shipping_rounded
                                        : Icons.fiber_manual_record,
                            size: status == 'pending' ? 10 : 16,
                            color: status == 'done'
                                ? AppColors.primaryDark
                                : isBlocked
                                    ? const Color(0xFFEA580C)
                                    : status == 'in-progress'
                                        ? const Color(0xFFF59E0B)
                                        : AppColors.subtitle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                seg['name'] as String,
                                style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.title),
                              ),
                              if (issue != null)
                                Text(
                                  issue,
                                  style: GoogleFonts.poppins(fontSize: 11, color: const Color(0xFFEA580C), fontWeight: FontWeight.w500),
                                ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(seg['distance'] as String, style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.subtitle)),
                            Text(
                              status == 'done'
                                  ? 'Completada'
                                  : isBlocked
                                      ? 'Bloqueada'
                                      : status == 'in-progress'
                                          ? 'En curso'
                                          : 'Pendiente',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: status == 'done'
                                    ? AppColors.primaryDark
                                    : isBlocked
                                        ? const Color(0xFFEA580C)
                                        : status == 'in-progress'
                                            ? const Color(0xFFF59E0B)
                                            : AppColors.subtitle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          isOpen ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                          color: AppColors.subtitle,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),

                // Píldoras de cambio de estado en el acordeón
                if (isOpen)
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: Color(0xFFF1F5F9), width: 1)),
                    ),
                    child: Row(
                      children: statusOptions.map((opt) {
                        final isSelected = status == opt['key'];
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2.0),
                            child: OutlinedButton(
                              onPressed: () => _updateSegmentStatus(index, opt['key'] as String),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: isSelected ? (opt['color'] as Color).withValues(alpha: 0.15) : Colors.white,
                                side: BorderSide(
                                  color: isSelected ? (opt['color'] as Color) : const Color(0xFFE2E8F0),
                                  width: isSelected ? 1.8 : 1.0,
                                ),
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(
                                opt['label'] as String,
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: opt['color'] as Color,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          );
        }),

        const SizedBox(height: 12),

        // Botón para abrir la Auditoría y Cierre
        ValueListenableBuilder<String>(
          valueListenable: WorkerService.shiftStatusNotifier,
          builder: (context, shiftStatus, _) {
            final isEnCurso = shiftStatus == 'En Curso' || DriverLocationService.isTransmitting;
            final isDriver = SessionStorage.isDriver;

            if (!isEnCurso) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                alignment: Alignment.center,
                child: Text(
                  shiftStatus == 'Pendiente'
                      ? 'El recorrido aún no ha sido iniciado'
                      : 'Recorrido finalizado exitosamente',
                  style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.subtitle, fontWeight: FontWeight.w500),
                ),
              );
            }

            if (!isDriver) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.secondaryBorder),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Solo el conductor puede finalizar el recorrido',
                  style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.primaryDark, fontWeight: FontWeight.w600),
                ),
              );
            }

            return SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _openAuditScreen,
                icon: const Icon(Icons.fact_check_rounded, color: Colors.white),
                label: Text(
                  'Finalizar Recorrido y Auditar Tramos',
                  style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMetricCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.secondaryBorder, width: 1.5),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        children: [
          Text(
            value,
            style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.poppins(fontSize: 11, color: AppColors.subtitle),
          ),
        ],
      ),
    );
  }
}
