import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/session_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_styles.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/eco_button.dart';
import '../../../core/widgets/eco_header_wave.dart';
import '../../../core/widgets/eco_pill_selector.dart';
import '../../../data/models/shift_model.dart';
import '../../../data/services/auth_service.dart';
import '../../../data/services/citizen_service.dart';
import '../../citizen/presentation/citizen_shell_screen.dart';

class RegisterCitizenScreen extends StatefulWidget {
  const RegisterCitizenScreen({super.key});

  @override
  State<RegisterCitizenScreen> createState() => _RegisterCitizenScreenState();
}

class _RegisterCitizenScreenState extends State<RegisterCitizenScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dniController = TextEditingController();
  final _nombresController = TextEditingController();
  final _apellidosController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _telefonoController = TextEditingController();
  final _direccionController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  List<ShiftZone> _availableZones = [];
  int? _selectedZoneId;
  bool _isLoadingZones = true;

  // Mapa interactivo y delimitación de sector
  GoogleMapController? _mapController;
  LatLng? _selectedHomeLocation;
  final Set<Polygon> _polygons = {};
  final Set<Marker> _markers = {};
  bool _isLocatingUser = false;
  String? _locationStatusMessage;
  bool _isLocationInsideZone = true;

  @override
  void initState() {
    super.initState();
    _loadZones();
  }

  Future<void> _loadZones() async {
    try {
      final zones = await CitizenService.getZones();
      if (mounted) {
        setState(() {
          _availableZones = zones;
          _isLoadingZones = false;
          if (zones.isNotEmpty) {
            _selectedZoneId = zones.first.id;
            _updateZonePolygon(_selectedZoneId);
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingZones = false);
      }
    }
  }

  void _updateZonePolygon(int? zoneId) {
    _polygons.clear();
    if (zoneId == null || _availableZones.isEmpty) return;

    final zone = _availableZones.firstWhere(
      (z) => z.id == zoneId,
      orElse: () => _availableZones.first,
    );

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
        } else if (type == 'MultiPolygon' && coords != null && coords.isNotEmpty) {
          final poly = coords.first as List<dynamic>;
          if (poly.isNotEmpty) {
            final ring = poly.first as List<dynamic>;
            for (final pt in ring) {
              final p = pt as List<dynamic>;
              polygonCoords.add(LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()));
            }
          }
        }
      } catch (_) {}
    }

    if (polygonCoords.isEmpty) {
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
        strokeColor: AppColors.primaryDark,
        strokeWidth: 2,
        fillColor: AppColors.primary.withValues(alpha: 0.18),
      ),
    );

    // Calcular centroide del polígono
    double sumLat = 0;
    double sumLng = 0;
    for (final pt in polygonCoords) {
      sumLat += pt.latitude;
      sumLng += pt.longitude;
    }
    final centroid = LatLng(sumLat / polygonCoords.length, sumLng / polygonCoords.length);

    // Si aún no ha seleccionado pin, inicializarlo en el centro del sector
    if (_selectedHomeLocation == null) {
      _selectedHomeLocation = centroid;
      _isLocationInsideZone = true;
      _locationStatusMessage = '📍 Pin fijado en el centro de ${zone.nombre}';
    } else {
      _checkPointInPolygon(_selectedHomeLocation!, polygonCoords);
    }

    _updateHomeMarker();

    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(centroid, 14.5),
    );
  }

  bool _isPointInsidePolygon(LatLng point, List<LatLng> polygon) {
    if (polygon.length < 3) return false;
    bool inside = false;
    int j = polygon.length - 1;
    for (int i = 0; i < polygon.length; i++) {
      final pi = polygon[i];
      final pj = polygon[j];
      if ((pi.latitude > point.latitude) != (pj.latitude > point.latitude) &&
          (point.longitude < (pj.longitude - pi.longitude) * (point.latitude - pi.latitude) / (pj.latitude - pi.latitude) + pi.longitude)) {
        inside = !inside;
      }
      j = i;
    }
    return inside;
  }

  void _checkPointInPolygon(LatLng point, List<LatLng> polygonCoords) {
    final inside = _isPointInsidePolygon(point, polygonCoords);
    _isLocationInsideZone = inside;
    if (inside) {
      _locationStatusMessage = '📍 Domicilio dentro del límite de este sector';
    } else {
      _locationStatusMessage = '⚠️ El pin seleccionado se encuentra fuera del límite de este sector';
    }
  }

  void _onMapTapped(LatLng position) {
    setState(() {
      _selectedHomeLocation = position;
      if (_polygons.isNotEmpty) {
        _checkPointInPolygon(position, _polygons.first.points);
      }
      _updateHomeMarker();
    });
  }

  void _updateHomeMarker() {
    _markers.clear();
    if (_selectedHomeLocation != null) {
      _markers.add(
        Marker(
          markerId: const MarkerId('home_location'),
          position: _selectedHomeLocation!,
          draggable: true,
          infoWindow: const InfoWindow(
            title: '📍 Mi Domicilio',
            snippet: 'Arrastra o toca el mapa para ajustar',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          onDragEnd: (newPos) {
            setState(() {
              _selectedHomeLocation = newPos;
              if (_polygons.isNotEmpty) {
                _checkPointInPolygon(newPos, _polygons.first.points);
              }
            });
          },
        ),
      );
    }
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _isLocatingUser = true);
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Permiso de GPS denegado. Habilítelo en ajustes.')),
          );
        }
        return;
      }
      if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition();
        final currentLatLng = LatLng(pos.latitude, pos.longitude);

        // Detectar si pertenece a una zona registrada
        final detected = await CitizenService.detectZone(pos.latitude, pos.longitude);
        if (detected != null) {
          final detectedZoneId = detected.zona.id;
          final zoneExists = _availableZones.any((z) => z.id == detectedZoneId);
          if (zoneExists) {
            _selectedZoneId = detectedZoneId;
          }
        }

        if (mounted) {
          setState(() {
            _selectedHomeLocation = currentLatLng;
            _updateZonePolygon(_selectedZoneId);
            _mapController?.animateCamera(
              CameraUpdate.newLatLngZoom(currentLatLng, 16.0),
            );
          });
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo obtener la posición GPS')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLocatingUser = false);
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    _dniController.dispose();
    _nombresController.dispose();
    _apellidosController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _telefonoController.dispose();
    _direccionController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await AuthService.registerCitizen(
        dni: _dniController.text,
        nombres: _nombresController.text,
        apellidos: _apellidosController.text,
        email: _emailController.text,
        password: _passwordController.text,
        telefono: _telefonoController.text,
        direccion: _direccionController.text,
        latitud: _selectedHomeLocation?.latitude,
        longitud: _selectedHomeLocation?.longitude,
        zonaId: _selectedZoneId,
      );

      if (_selectedHomeLocation != null) {
        await SessionStorage.updateUserLocation(
          _selectedHomeLocation!.latitude,
          _selectedHomeLocation!.longitude,
        );
      }

      if (_selectedZoneId != null && _availableZones.isNotEmpty) {
        final zone = _availableZones.firstWhere(
          (z) => z.id == _selectedZoneId,
          orElse: () => _availableZones.first,
        );
        await SessionStorage.updateUserZone(
          zonaId: zone.id,
          zonaNombre: zone.nombre,
        );
      }

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => CitizenShellScreen(initialZoneId: _selectedZoneId)),
        (route) => false,
      );
    } on ApiException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      setState(() {
        _errorMessage = 'No se pudo completar el registro. Verifique sus datos.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Cabecera curva con botón de retorno
            Stack(
              children: [
                const EcoHeaderWave(height: 220),
                Positioned(
                  top: 40,
                  left: 12,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),

            // Contenedor del Formulario
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Selector tipo píldora
                    EcoPillSelector(
                      options: const ['Iniciar sesión', 'Crear cuenta'],
                      selectedIndex: 1,
                      onSelect: (index) {
                        if (index == 0) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                    const SizedBox(height: 20),

                    // Título y Bajada
                    Text('Registro de Ciudadano', style: AppTypography.h2),
                    const SizedBox(height: 4),
                    Text(
                      'Crea tu cuenta para consultar rutas, horarios y seguir en vivo el camión recolector.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 20),

                    // Error Banner
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorLight,
                          borderRadius: AppStyles.borderMedium,
                          border: Border.all(color: AppColors.errorBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: GoogleFonts.poppins(
                                  color: AppColors.error,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // DNI
                    Text('DNI (8 DÍGITOS)', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _dniController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: 'Ej. 72345678',
                        prefixIcon: const Icon(Icons.badge_outlined, color: AppColors.textMuted, size: 20),
                      ),
                      keyboardType: TextInputType.number,
                      maxLength: 8,
                      validator: (v) {
                        if (v == null || v.trim().length != 8) {
                          return 'El DNI debe tener exactamente 8 dígitos';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Nombres
                    Text('NOMBRES', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _nombresController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: 'Ingresa tus nombres',
                        prefixIcon: const Icon(Icons.person_outline, color: AppColors.textMuted, size: 20),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingrese sus nombres' : null,
                    ),
                    const SizedBox(height: 16),

                    // Apellidos
                    Text('APELLIDOS', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _apellidosController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: 'Ingresa tus apellidos',
                        prefixIcon: const Icon(Icons.person_outline, color: AppColors.textMuted, size: 20),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingrese sus apellidos' : null,
                    ),
                    const SizedBox(height: 16),

                    // Correo
                    Text('CORREO ELECTRÓNICO', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _emailController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: 'nombre@correo.com',
                        prefixIcon: const Icon(Icons.email_outlined, color: AppColors.textMuted, size: 20),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || !v.contains('@')) {
                          return 'Ingrese un correo electrónico válido';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Contraseña
                    Text('CONTRASEÑA (MÍNIMO 6 CARACTERES)', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _passwordController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: '••••••••',
                        prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textMuted, size: 20),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            color: AppColors.textMuted,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                      obscureText: _obscurePassword,
                      validator: (v) => (v == null || v.length < 6)
                          ? 'La contraseña debe tener al menos 6 caracteres'
                          : null,
                    ),
                    const SizedBox(height: 16),

                    // Teléfono
                    Text('TELÉFONO / CELULAR (OPCIONAL)', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _telefonoController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: '987 654 321',
                        prefixIcon: const Icon(Icons.phone_outlined, color: AppColors.textMuted, size: 20),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),

                    // Dirección
                    Text('DIRECCIÓN DE RESIDENCIA (OPCIONAL)', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _direccionController,
                      style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                      decoration: AppStyles.inputDecoration(
                        hintText: 'Av. o Calle, Nro / Urb',
                        prefixIcon: const Icon(Icons.home_outlined, color: AppColors.textMuted, size: 20),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Selector de Zona / Sector Municipal
                    Text('SECTOR / ZONA DE COBERTURA', style: AppTypography.labelUppercase),
                    const SizedBox(height: 6),
                    _isLoadingZones
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12.0),
                            child: Center(
                              child: SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                              ),
                            ),
                          )
                        : DropdownButtonFormField<int>(
                            value: _selectedZoneId,
                            decoration: AppStyles.inputDecoration(
                              hintText: 'Selecciona tu sector',
                              prefixIcon: const Icon(Icons.location_city_outlined, color: AppColors.textMuted, size: 20),
                            ),
                            style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textPrimary),
                            items: _availableZones.map((z) {
                              return DropdownMenuItem<int>(
                                value: z.id,
                                child: Text('${z.codigo} - ${z.nombre}'),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() {
                                _selectedZoneId = val;
                                _updateZonePolygon(val);
                              });
                            },
                            validator: (val) => val == null ? 'Seleccione su sector de recojo' : null,
                          ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, color: Color(0xFF16A34A), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Si resides fuera del área directa de recojo municipal (ej. Tumán u otras localidades), puedes elegir el sector municipal de tu interés para consultar horarios y monitorear los camiones.',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: const Color(0xFF166534),
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Delimitación del Sector y Fijación de Domicilio en Mapa
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('UBICACIÓN DE TU CASA EN EL MAPA', style: AppTypography.labelUppercase),
                        if (_isLocatingUser)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppStyles.cardShadow,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          // Barra superior con botón GPS
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            color: const Color(0xFFF8FAF8),
                            child: Row(
                              children: [
                                const Icon(Icons.touch_app_outlined, size: 16, color: AppColors.textMuted),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Toca el mapa o arrastra el pin 📍 para fijar tu casa',
                                    style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
                                  ),
                                ),
                                InkWell(
                                  onTap: _isLocatingUser ? null : _useCurrentLocation,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.my_location, size: 13, color: AppColors.primaryDark),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Mi GPS',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primaryDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Lienzo interactivo del mapa con polígono del sector
                          SizedBox(
                            height: 230,
                            child: GoogleMap(
                              initialCameraPosition: CameraPosition(
                                target: _selectedHomeLocation ?? const LatLng(-6.77137, -79.84088),
                                zoom: 14.5,
                              ),
                              polygons: _polygons,
                              markers: _markers,
                              onMapCreated: (controller) {
                                _mapController = controller;
                                if (_selectedZoneId != null) {
                                  _updateZonePolygon(_selectedZoneId);
                                }
                              },
                              onTap: _onMapTapped,
                              gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                                Factory<OneSequenceGestureRecognizer>(
                                  () => EagerGestureRecognizer(),
                                ),
                              },
                              zoomControlsEnabled: false,
                              mapToolbarEnabled: false,
                              myLocationButtonEnabled: false,
                            ),
                          ),
                          // Barra de estado de coordenadas y delimitación
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            color: _isLocationInsideZone ? const Color(0xFFF0FDF4) : const Color(0xFFFEF3C7),
                            child: Row(
                              children: [
                                Icon(
                                  _isLocationInsideZone ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                                  size: 15,
                                  color: _isLocationInsideZone ? const Color(0xFF16A34A) : const Color(0xFFD97706),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _locationStatusMessage ??
                                        (_selectedHomeLocation != null
                                            ? '📍 Coordenadas: ${_selectedHomeLocation!.latitude.toStringAsFixed(4)}, ${_selectedHomeLocation!.longitude.toStringAsFixed(4)}'
                                            : 'Selecciona la ubicación de tu domicilio'),
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: _isLocationInsideZone ? const Color(0xFF166534) : const Color(0xFF92400E),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),

                    // Botón Crear Cuenta
                    EcoButton(
                      text: 'Crear Cuenta Ciudadana',
                      isLoading: _isLoading,
                      onPressed: _handleRegister,
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
