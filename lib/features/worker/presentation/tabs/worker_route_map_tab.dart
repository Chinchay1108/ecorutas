import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../../core/services/location_access.dart';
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
  late final AppLifecycleListener _locationLifecycle;

  // Centro por defecto: Chiclayo, Lambayeque
  LatLng _center = const LatLng(-6.77137, -79.84088);

  final Set<Polygon> _polygons = {};
  final Set<Polyline> _polylines = {};
  final Set<Marker> _markers = {};

  Timer? _truckPollingTimer;
  LatLng? _serverTruckPosition;
  double? _serverTruckHeading;
  BitmapDescriptor? _truckMarkerIcon = TruckMarkerHelper.cachedTruckIcon;

  @override
  void initState() {
    super.initState();
    _loadTruckMarkerIcon();
    _locationLifecycle = AppLifecycleListener(onResume: _refreshLocationPermission);
    DriverLocationService.lastPositionNotifier.addListener(_onPositionChanged);
    _loadShiftAndPrepareMap();
    _startTruckPolling();
  }

  Future<void> _loadTruckMarkerIcon() async {
    try {
      await TruckMarkerHelper.preload();
      final icon = await TruckMarkerHelper.getTruckMarker();
      if (mounted) setState(() => _truckMarkerIcon = icon);
    } catch (e) {
      debugPrint('Error cargando icono de camion en worker: $e');
    }
  }

  @override
  void dispose() {
    _locationLifecycle.dispose();
    DriverLocationService.lastPositionNotifier.removeListener(_onPositionChanged);
    _truckPollingTimer?.cancel();
    super.dispose();
  }

  void _onPositionChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _startTruckPolling() {
    _truckPollingTimer?.cancel();
    _truckPollingTimer = Timer.periodic(const Duration(seconds: 4), (_) => _pollTruckPosition());
  }

  Future<void> _pollTruckPosition() async {
    if (_shift != null && _shift!.estadoCamion != 'En Curso') {
      return;
    }
    try {
      final trucks = await CitizenService.getActiveTrucks(zonaId: _shift?.zona?.id).catchError((_) => <ActiveTruck>[]);
      final matchingTruck = trucks.where((t) {
        if (_shift?.vehiculo != null) {
          final shiftPlaca = _shift!.vehiculo!['placa']?.toString().toUpperCase();
          if (shiftPlaca != null && t.vehiculoPlaca.toUpperCase() == shiftPlaca) return true;
        }
        return false;
      }).firstOrNull ?? trucks.firstOrNull;

      if (matchingTruck != null && mounted) {
        setState(() {
          _serverTruckPosition = LatLng(matchingTruck.lat, matchingTruck.lng);
          _serverTruckHeading = matchingTruck.rumbo;
        });
      }
    } catch (_) {}
  }

  LatLng? _getEffectiveTruckPosition() {
    // Si el recorrido ya finalizó, mostrar fija la última posición registrada al finalizar
    if (_shift != null && _shift!.estadoCamion == 'Finalizado') {
      if (_shift!.ultimaLat != null && _shift!.ultimaLng != null) {
        return LatLng(_shift!.ultimaLat!, _shift!.ultimaLng!);
      }
      if (_serverTruckPosition != null) {
        return _serverTruckPosition;
      }
    }
    final driverPos = DriverLocationService.lastPositionNotifier.value;
    if (driverPos != null && _shift?.estadoCamion == 'En Curso') {
      return LatLng(driverPos.latitude, driverPos.longitude);
    }
    if (_serverTruckPosition != null) {
      return _serverTruckPosition;
    }
    if (_shift?.ultimaLat != null && _shift?.ultimaLng != null) {
      return LatLng(_shift!.ultimaLat!, _shift!.ultimaLng!);
    }
    if (_shift?.zona?.rutas != null && _shift!.zona!.rutas.isNotEmpty) {
      final pts = _shift!.zona!.rutas.first.puntos;
      if (pts.isNotEmpty) {
        return LatLng(pts.first.lat, pts.first.lng);
      }
    }
    if (_shift != null && _shift!.hasSchedule) {
      return _center;
    }
    return null;
  }

  Future<void> _loadShiftAndPrepareMap() async {
    setState(() => _isLoading = true);

    try {
      await _refreshLocationPermission();
      if (_hasLocationPermission && mounted) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationAccess.positionSettings,
        );
        _center = LatLng(pos.latitude, pos.longitude);
      }
    } catch (_) {}

    try {
      final shift = await WorkerService.getShiftToday();
      _shift = shift;

      if (shift.ultimaLat != null && shift.ultimaLng != null) {
        _serverTruckPosition = LatLng(shift.ultimaLat!, shift.ultimaLng!);
        _center = _serverTruckPosition!;
      }

      if (shift.estadoCamion == 'En Curso' &&
          shift.isDriver &&
          shift.detalleId != null &&
          !DriverLocationService.transmittingNotifier.value) {
        DriverLocationService.startTracking(shift.detalleId!);
      } else if (shift.estadoCamion != 'En Curso' && DriverLocationService.isTransmitting) {
        DriverLocationService.stopTracking();
      }

      if (shift.zona != null) {
        _buildZonePolygon(shift.zona!);
        if (shift.zona!.rutas.isNotEmpty) {
          await _buildRoutePoints(shift.zona!.rutas);
        }
      }

      await _pollTruckPosition();
    } catch (e) {
      debugPrint('Error cargando turno asignado: $e');
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshLocationPermission() async {
    final access = await LocationAccess.check(request: false);
    if (mounted) setState(() => _hasLocationPermission = access == LocationAccess.granted);
  }

  Future<void> _centerOnMyLocation() async {
    final access = await LocationAccess.check();
    if (!mounted) return;
    setState(() => _hasLocationPermission = access == LocationAccess.granted);
    if (!_hasLocationPermission) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(access.message)));
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: LocationAccess.positionSettings,
      );
      if (mounted) {
        _googleMapController?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(pos.latitude, pos.longitude), 15.5));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo obtener la posición GPS.')),
        );
      }
    }
  }

  void _buildZonePolygon(ShiftZone zona) {
    _polygons.clear();
    final List<LatLng> coords = [];

    if (zona.perimetroGeoJson != null && zona.perimetroGeoJson!.isNotEmpty) {
      try {
        final data = jsonDecode(zona.perimetroGeoJson!) as Map<String, dynamic>;
        final type = data['type'] as String?;
        final coordinates = data['coordinates'] as List<dynamic>?;

        if (type == 'Polygon' && coordinates != null && coordinates.isNotEmpty) {
          final ring = coordinates.first as List<dynamic>;
          for (final pt in ring) {
            final p = pt as List<dynamic>;
            coords.add(LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()));
          }
        }
      } catch (_) {}
    }

    if (coords.isNotEmpty) {
      _polygons.add(
        Polygon(
          polygonId: PolygonId('zona_${zona.id}'),
          points: coords,
          strokeColor: AppColors.primary,
          strokeWidth: 3,
          fillColor: AppColors.primary.withValues(alpha: 0.18),
        ),
      );
    }
  }

  Future<void> _buildRoutePoints(List<ShiftRoute> rutas) async {
    _polylines.clear();
    _markers.clear();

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

        final BitmapDescriptor markerIcon = await TruckMarkerHelper.getRoutePointMarker(pt.tipo);

        _markers.add(
          Marker(
            markerId: MarkerId('pt_${pt.id}'),
            position: pos,
            anchor: const Offset(0.5, 0.5),
            zIndex: 2,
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

    final List<LatLng> streetPath = decodedRoutePoints.isNotEmpty ? decodedRoutePoints : List.from(waypoints);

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

  void _showEmergencyConfirmDialog() {
    String selectedReason = 'Avería Mecánica Grave';
    final reasons = [
      'Avería Mecánica Grave',
      'Accidente de Tránsito',
      'Emergencia Médica de Cuadrilla',
      'Riesgo de Seguridad / Asalto',
      'Bloqueo Total Infranqueable',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.emergency_rounded, color: Color(0xFFDC2626), size: 28),
              const SizedBox(width: 8),
              Text(
                'ALERTA DE EMERGENCIA',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Esta alerta notificará de inmediato a la central de monitoreo municipal.',
                style: GoogleFonts.poppins(fontSize: 13, color: AppColors.subtitle),
              ),
              const SizedBox(height: 14),
              Text(
                'Motivo de la Emergencia:',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: selectedReason,
                isExpanded: true,
                decoration: InputDecoration(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: GoogleFonts.poppins(fontSize: 13)))).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedReason = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('Cancelar', style: GoogleFonts.poppins(color: AppColors.textSecondary)),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                _triggerSosAlert(selectedReason);
              },
              icon: const Icon(Icons.warning_amber_rounded, size: 18, color: Colors.white),
              label: Text('Emitir Alerta SOS', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _triggerSosAlert(String reason) async {
    final pos = _getEffectiveTruckPosition();
    final user = SessionStorage.user;
    final userName = user?['nombres'] != null
        ? '${user!['nombres']} ${user['apellidos'] ?? ''}'.trim()
        : 'Cuadrilla';

    final incident = WorkerIncident(
      id: 'sos-${DateTime.now().millisecondsSinceEpoch}',
      tipo: 'Emergencia SOS',
      tag: 'SOS',
      descripcion: 'ALERTA SOS EMITIDA: $reason. Cuadrilla requiere asistencia inmediata de la central.',
      hora: '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')}',
      author: userName,
      route: _shift?.zona?.nombre,
      estado: 'en_revision',
      status: 'Crítico',
      critical: true,
      resolved: false,
      lat: pos?.latitude,
      lng: pos?.longitude,
    );

    WorkerIncidentService.addIncident(incident);
    try {
      await WorkerIncidentService.reportIncident(
        tipo: 'Emergencia SOS',
        descripcion: 'ALERTA SOS EMITIDA: $reason. Cuadrilla requiere asistencia inmediata de la central.',
        lat: pos?.latitude,
        lng: pos?.longitude,
        route: _shift?.zona?.nombre,
        critical: true,
      );
    } catch (_) {}

    if (mounted) {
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
  }

  Future<void> _handleFinalizarRecorridoDirecto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.flag_rounded, color: Color(0xFF15803D), size: 26),
            const SizedBox(width: 8),
            Text(
              'Finalizar Recorrido',
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ],
        ),
        content: Text(
          '¿Estás seguro de que deseas finalizar el recorrido del turno de hoy?\n\nSe registrará la hora de cierre y el recorrido pasará a estado Finalizado.',
          style: GoogleFonts.poppins(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: GoogleFonts.poppins(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF15803D),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              'Sí, Finalizar',
              style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await WorkerService.finishShift();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Recorrido finalizado exitosamente.',
                style: GoogleFonts.poppins(color: Colors.white),
              ),
              backgroundColor: AppColors.primary,
            ),
          );
          await _loadShiftAndPrepareMap();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error al finalizar recorrido: $e', style: GoogleFonts.poppins(color: Colors.white)),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: _buildGoogleMapView(),
      ),
    );
  }

  Widget _buildGoogleMapView() {
    return Stack(
      children: [
        // Mapa interactivo Google Maps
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
                markerId: MarkerId(_truckMarkerIcon != null ? 'camion_en_vivo_custom' : 'camion_en_vivo'),
                position: _getEffectiveTruckPosition()!,
                anchor: const Offset(0.5, 0.5),
                zIndex: 100,
                icon: _truckMarkerIcon ??
                    TruckMarkerHelper.cachedTruckIcon ??
                    BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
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
                    _shift?.zona != null ? 'Sector: ${_shift!.zona!.nombre}' : 'Sector Asignado',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppColors.title,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.my_location_rounded, color: AppColors.primaryDark, size: 20),
                  tooltip: 'Centrar en mi ubicación',
                  onPressed: _centerOnMyLocation,
                ),
              ],
            ),
          ),
        ),

        // Botón SOS de Emergencia Flotante Superior Derecho
        Positioned(
          top: 76,
          right: 16,
          child: FloatingActionButton.small(
            heroTag: 'sos_fab',
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            elevation: 4,
            onPressed: _showEmergencyConfirmDialog,
            tooltip: 'Emitir Alerta SOS de Emergencia',
            child: const Icon(Icons.emergency_rounded, size: 22),
          ),
        ),

        // Botones Inferiores Flotantes: Reportar Novedad + Finalizar Recorrido
        Positioned(
          bottom: MediaQuery.of(context).padding.bottom + 16,
          left: 16,
          right: 16,
          child: ValueListenableBuilder<String?>(
            valueListenable: WorkerService.shiftStatusNotifier,
            builder: (context, currentStatus, _) {
              final isDriver = SessionStorage.isDriver;
              final isEnCurso = currentStatus == 'En Curso';
              final isPendiente = currentStatus == 'Pendiente';

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Botón 1: Reportar Novedad en Ruta (Solo si el recorrido ya inició)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: isEnCurso
                          ? () => EcoIncidentDialog.show(
                              context,
                              autoCaptureGps: true,
                              programacionDetalleId: _shift?.detalleId,
                              route: _shift?.zona?.nombre,
                            )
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

                  // Botón 2: Finalizar Recorrido directo (Solo si está en curso y es conductor)
                  if (isEnCurso) ...[
                    const SizedBox(height: 8),
                    if (isDriver)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _handleFinalizarRecorridoDirecto,
                          icon: const Icon(Icons.flag_rounded, color: Colors.white, size: 20),
                          label: Text(
                            'Finalizar Recorrido',
                            style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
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
}
