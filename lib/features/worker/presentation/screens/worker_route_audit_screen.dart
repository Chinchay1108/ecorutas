import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../data/models/worker_incident_model.dart';
import '../../../../data/services/driver_location_service.dart';
import '../../../../data/services/worker_incident_service.dart';
import '../../../../data/services/worker_service.dart';

class RouteSegmentAuditItem {
  final String name;
  final String distance;
  bool isCompleted;
  String? issueTag;
  String? observation;
  File? photoFile;

  RouteSegmentAuditItem({
    required this.name,
    required this.distance,
    this.isCompleted = true,
    this.issueTag,
    this.observation,
    this.photoFile,
  });
}

class WorkerRouteAuditScreen extends StatefulWidget {
  final List<Map<String, dynamic>> initialSegments;
  final VoidCallback? onCompleted;

  const WorkerRouteAuditScreen({
    super.key,
    required this.initialSegments,
    this.onCompleted,
  });

  @override
  State<WorkerRouteAuditScreen> createState() => _WorkerRouteAuditScreenState();
}

class _WorkerRouteAuditScreenState extends State<WorkerRouteAuditScreen> {
  late List<RouteSegmentAuditItem> _items;
  bool _isSubmitting = false;
  final ImagePicker _picker = ImagePicker();

  final List<String> _issueOptions = [
    'Obras en la vía',
    'Acceso bloqueado',
    'Zona peligrosa',
    'Contenedor lleno',
    'Vehículo mal estacionado',
    'Vecino ausente',
    'Otro motivo',
  ];

  @override
  void initState() {
    super.initState();
    _items = widget.initialSegments.map((s) {
      final status = s['status'] as String? ?? 'done';
      final issue = s['issue'] as String?;
      return RouteSegmentAuditItem(
        name: s['name'] as String? ?? 'Calle',
        distance: s['distance'] as String? ?? '1.0 km',
        isCompleted: status != 'blocked',
        issueTag: issue ?? (status == 'blocked' ? 'Obras en la vía' : null),
      );
    }).toList();
  }

  int get _completedCount => _items.where((i) => i.isCompleted).length;
  int get _totalCount => _items.length;
  double get _percentage => _totalCount > 0 ? (_completedCount / _totalCount) * 100 : 0.0;

  Future<void> _pickPhoto(RouteSegmentAuditItem item) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (picked != null) {
        setState(() {
          item.photoFile = File(picked.path);
        });
      }
    } catch (_) {
      // Fallback a galería si la cámara no está disponible
      try {
        final XFile? gallery = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1024,
          imageQuality: 80,
        );
        if (gallery != null) {
          setState(() {
            item.photoFile = File(gallery.path);
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _submitAudit() async {
    setState(() => _isSubmitting = true);

    try {
      // Registrar novedades automáticas para cada calle que no fue completada
      for (final item in _items) {
        if (!item.isCompleted) {
          final tag = item.issueTag ?? 'Obstáculo vial';
          final desc = item.observation != null && item.observation!.trim().isNotEmpty
              ? item.observation!.trim()
              : 'No se pudo completar el recojo en ${item.name} por motivo de: $tag.';

          final incident = WorkerIncident(
            id: DateTime.now().millisecondsSinceEpoch,
            author: 'Carlos Ruiz',
            text: desc,
            time: 'Hace un momento',
            type: 'worker',
            tag: tag,
            route: item.name,
            photo: item.photoFile != null,
            photoPath: item.photoFile?.path,
            status: 'en_revision',
            critical: tag == 'Zona peligrosa' || tag == 'Acceso bloqueado',
            resolved: false,
          );

          WorkerIncidentService.addIncident(incident);
        }
      }

      // Detener transmisión GPS
      DriverLocationService.stopTracking();

      // Finalizar turno en backend
      await WorkerService.finishShift();

      if (!mounted) return;

      widget.onCompleted?.call();

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Recorrido Finalizado',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Text(
            'Se registraron $_completedCount de $_totalCount calles completadas.\nEl reporte del turno y las observaciones fueron enviados a la central.',
            style: GoogleFonts.poppins(fontSize: 13, height: 1.5),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop(true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
              ),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error al enviar auditoría de recorrido')),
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
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cierre y Auditoría de Recorrido',
              style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Text(
              'Validación de tramos atendidos por cuadrilla',
              style: GoogleFonts.poppins(fontSize: 11, color: AppColors.onPrimaryMuted),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Banner de Métricas de Progreso
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.secondaryBorder, width: 1.2)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Progreso General',
                      style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.title),
                    ),
                    Text(
                      '$_completedCount / $_totalCount calles (${_percentage.round()}%)',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: _percentage >= 90 ? AppColors.primaryDark : const Color(0xFFEA580C),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _totalCount > 0 ? _completedCount / _totalCount : 0.0,
                    minHeight: 8,
                    backgroundColor: AppColors.secondaryLight,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _percentage >= 90 ? AppColors.primary : const Color(0xFFF59E0B),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'El GPS pre-evaluó los tramos recorridos. Si alguna calle no pudo atenderse, desmárcala para indicar la causa.',
                  style: GoogleFonts.poppins(fontSize: 11.5, color: AppColors.subtitle, height: 1.4),
                ),
              ],
            ),
          ),

          // Lista de Calles / Tramos con selector y foto opcional
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final item = _items[index];
                return Container(
                  decoration: BoxDecoration(
                    color: item.isCompleted ? Colors.white : const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: item.isCompleted ? AppColors.secondaryBorder : const Color(0xFFFED7AA),
                      width: 1.5,
                    ),
                    boxShadow: AppStyles.cardShadow,
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: item.isCompleted ? AppColors.secondaryLight : const Color(0xFFFEE2E2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              item.isCompleted ? Icons.check_circle_rounded : Icons.warning_rounded,
                              color: item.isCompleted ? AppColors.primaryDark : const Color(0xFFDC2626),
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: AppColors.title,
                                  ),
                                ),
                                Text(
                                  'Longitud: ${item.distance}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: AppColors.subtitle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: item.isCompleted,
                            activeTrackColor: AppColors.primary,
                            onChanged: (val) {
                              setState(() {
                                item.isCompleted = val;
                                if (!val && item.issueTag == null) {
                                  item.issueTag = _issueOptions.first;
                                }
                              });
                            },
                          ),
                        ],
                      ),

                      // Si está desmarcada (bloqueada o incompleta): formulario de observación y foto opcional
                      if (!item.isCompleted) ...[
                        const Divider(height: 20, color: Color(0xFFFED7AA)),
                        Text(
                          'Motivo del impedimento en ${item.name}:',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF9A3412),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFDBA74)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: item.issueTag ?? _issueOptions.first,
                              isExpanded: true,
                              icon: const Icon(Icons.arrow_drop_down, color: Color(0xFFEA580C)),
                              items: _issueOptions.map((opt) {
                                return DropdownMenuItem(
                                  value: opt,
                                  child: Text(opt, style: GoogleFonts.poppins(fontSize: 12.5)),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => item.issueTag = val);
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          onChanged: (val) => item.observation = val,
                          style: GoogleFonts.poppins(fontSize: 12.5),
                          decoration: InputDecoration(
                            hintText: 'Detalle o referencia del obstáculo...',
                            hintStyle: GoogleFonts.poppins(fontSize: 11.5, color: Colors.grey),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFFDBA74)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFFDBA74)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _pickPhoto(item),
                              icon: Icon(
                                item.photoFile != null ? Icons.photo_library : Icons.camera_alt_outlined,
                                size: 16,
                                color: const Color(0xFFEA580C),
                              ),
                              label: Text(
                                item.photoFile != null ? 'Foto adjuntada ✓' : 'Tomar Foto (Opcional)',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFEA580C),
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Color(0xFFFDBA74)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              ),
                            ),
                            if (item.photoFile != null) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => setState(() => item.photoFile = null),
                                child: const Icon(Icons.cancel, color: Colors.grey, size: 20),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),

          // Botón de Envío Inferior
          Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.secondaryBorder, width: 1.2)),
            ),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitAudit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.task_alt_rounded, color: Colors.white),
                label: Text(
                  _isSubmitting
                      ? 'Procesando Cierre...'
                      : _completedCount == _totalCount
                          ? 'Confirmar Todas ($totalCount/$totalCount) y Finalizar'
                          : 'Finalizar y Enviar Reporte ($_completedCount/$totalCount)',
                  style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  int get totalCount => _totalCount;
}
