import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../theme/app_typography.dart';
import '../../data/services/worker_incident_service.dart';
import 'eco_button.dart';

class EcoIncidentDialog extends StatefulWidget {
  final bool autoCaptureGps;
  final int? programacionDetalleId;
  final String? route;

  const EcoIncidentDialog({
    super.key,
    this.autoCaptureGps = true,
    this.programacionDetalleId,
    this.route,
  });

  static Future<bool?> show(
    BuildContext context, {
    bool autoCaptureGps = true,
    int? programacionDetalleId,
    String? route,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => EcoIncidentDialog(
        autoCaptureGps: autoCaptureGps,
        programacionDetalleId: programacionDetalleId,
        route: route,
      ),
    );
  }

  @override
  State<EcoIncidentDialog> createState() => _EcoIncidentDialogState();
}

class _EcoIncidentDialogState extends State<EcoIncidentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _descripcionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _selectedPhoto;

  final List<String> _tipos = [
    'Obstáculo vial',
    'Vía Bloqueada por Obras',
    'Contenedor Lleno o Dañado',
    'Avería Mecánica del Camión',
    'Accidente u Obstáculo',
    'Residuos Peligrosos / Inaccesibles',
    'Observación General',
  ];

  late String _selectedTipo;
  Position? _capturedPosition;
  bool _isGettingGps = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedTipo = _tipos.first;
    if (widget.autoCaptureGps) {
      _captureGps();
    }
  }

  @override
  void dispose() {
    _descripcionController.dispose();
    super.dispose();
  }

  Future<void> _captureGps() async {
    setState(() => _isGettingGps = true);
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        ),
      );
      if (mounted) {
        setState(() => _capturedPosition = pos);
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _isGettingGps = false);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (picked != null) {
        setState(() => _selectedPhoto = File(picked.path));
      }
    } catch (_) {
      try {
        final XFile? gallery = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1024,
          imageQuality: 80,
        );
        if (gallery != null) {
          setState(() => _selectedPhoto = File(gallery.path));
        }
      } catch (_) {}
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await WorkerIncidentService.reportIncident(
        tipo: _selectedTipo,
        descripcion: _descripcionController.text.trim(),
        lat: _capturedPosition?.latitude,
        lng: _capturedPosition?.longitude,
        photoPath: _selectedPhoto?.path,
        programacionDetalleId: widget.programacionDetalleId,
        route: widget.route,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Novedad registrada exitosamente.',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo enviar el reporte: $e', style: GoogleFonts.poppins()),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Barra indicadora de arrastre
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Cabecera del modal
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.amberLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.warning_amber_rounded, color: AppColors.amberDark, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Reportar Novedad en Ruta', style: AppTypography.h3),
                        Text(
                          'Registra problemas o incidencias durante el recorrido.',
                          style: AppTypography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Estado GPS Capturado
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: AppStyles.borderMedium,
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      _capturedPosition != null ? Icons.gps_fixed : Icons.gps_not_fixed,
                      size: 18,
                      color: _capturedPosition != null ? AppColors.primary : AppColors.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isGettingGps
                            ? 'Obteniendo coordenadas GPS...'
                            : (_capturedPosition != null
                                ? 'Ubicación GPS: ${_capturedPosition!.latitude.toStringAsFixed(4)}, ${_capturedPosition!.longitude.toStringAsFixed(4)}'
                                : 'Sin señal GPS registrada'),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: _capturedPosition != null ? AppColors.primary : AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 18, color: AppColors.primary),
                      onPressed: _isGettingGps ? null : _captureGps,
                      tooltip: 'Actualizar GPS',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tipo de Incidencia
              Text('TIPO DE INCIDENCIA', style: AppTypography.labelUppercase),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _selectedTipo,
                items: _tipos.map((t) {
                  return DropdownMenuItem(
                    value: t,
                    child: Text(t, style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textPrimary)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedTipo = val);
                },
                decoration: AppStyles.inputDecoration(hintText: 'Seleccione un tipo'),
              ),
              const SizedBox(height: 16),

              // Descripción / Detalle
              Text('DETALLE O OBSERVACIONES', style: AppTypography.labelUppercase),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descripcionController,
                maxLines: 3,
                style: GoogleFonts.poppins(fontSize: 13, color: AppColors.textPrimary),
                decoration: AppStyles.inputDecoration(
                  hintText: 'Escriba lo ocurrido (ej. calle cerrada, contenedor roto, avería...)',
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Ingrese una breve descripción' : null,
              ),
              const SizedBox(height: 16),

              // Adjuntar Foto Opcional
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickPhoto,
                    icon: Icon(
                      _selectedPhoto != null ? Icons.photo_library : Icons.camera_alt_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    label: Text(
                      _selectedPhoto != null ? 'Foto adjuntada ✓' : 'Adjuntar Foto (Opcional)',
                      style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.primary),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                  if (_selectedPhoto != null) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() => _selectedPhoto = null),
                      child: const Icon(Icons.cancel, color: Colors.grey, size: 22),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 22),

              // Botón de Envío
              EcoButton(
                text: 'Enviar Reporte de Novedad',
                icon: Icons.send_outlined,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
