import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/session_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_styles.dart';

class CommunityPost {
  final int id;
  final String author;
  final String text;
  final String time;
  final String tag;
  final Color tagColor;
  final String? photoPath;
  final String? zona;
  int likes;
  bool isLiked;

  CommunityPost({
    required this.id,
    required this.author,
    required this.text,
    required this.time,
    required this.tag,
    required this.tagColor,
    this.photoPath,
    this.zona,
    this.likes = 0,
    this.isLiked = false,
  });

  factory CommunityPost.fromJson(Map<String, dynamic> json) {
    final tag = json['tag']?.toString() ?? 'Comentario';
    Color tColor = AppColors.primary;
    if (tag == 'Punto Crítico') tColor = const Color(0xFFDC2626);
    if (tag == 'Aviso Vecinal') tColor = const Color(0xFFD97706);
    if (tag == 'Felicitación') tColor = const Color(0xFF16A34A);

    return CommunityPost(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      author: json['author']?.toString() ?? 'Vecino EcoRutas',
      text: json['text']?.toString() ?? '',
      time: json['time']?.toString() ?? 'Hace un momento',
      tag: tag,
      tagColor: tColor,
      photoPath: json['photo_url']?.toString() ?? json['photoPath']?.toString(),
      zona: json['zona']?.toString(),
      likes: json['likes'] is int ? json['likes'] : int.tryParse(json['likes']?.toString() ?? '0') ?? 0,
      isLiked: false,
    );
  }
}

class CitizenCommunityTab extends StatefulWidget {
  final String? zoneName;

  const CitizenCommunityTab({super.key, this.zoneName});

  @override
  State<CitizenCommunityTab> createState() => _CitizenCommunityTabState();
}

class _CitizenCommunityTabState extends State<CitizenCommunityTab> {
  bool _onlyMySector = true; // Por defecto filtrado a Mi Sector
  String _selectedFilter = 'Todos'; // 'Todos', 'Puntos Críticos', 'Avisos'
  final ImagePicker _picker = ImagePicker();
  bool _isLoading = false;

  // Publicaciones de la comunidad
  final List<CommunityPost> _posts = [];

  @override
  void initState() {
    super.initState();
    _fetchPosts();
  }

  Future<void> _fetchPosts() async {
    setState(() => _isLoading = true);
    try {
      final userZoneId = SessionStorage.userZoneId;
      var url = ApiConfig.citizenCommunity;
      if (_onlyMySector && userZoneId != null) {
        url += '?zona_id=$userZoneId';
      }
      final response = await ApiClient.get(url);
      if (response['success'] == true && response['data'] is List) {
        final list = (response['data'] as List)
            .map((item) => CommunityPost.fromJson(item as Map<String, dynamic>))
            .toList();

        if (mounted) {
          setState(() {
            _posts.clear();
            _posts.addAll(list);
          });
        }
      }
    } catch (_) {
      // Si falla la red, se mantiene el estado local
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<CommunityPost> get _filteredPosts {
    if (_selectedFilter == 'Puntos Críticos') {
      return _posts.where((p) => p.tag == 'Punto Crítico').toList();
    }
    if (_selectedFilter == 'Avisos') {
      return _posts.where((p) => p.tag == 'Aviso Vecinal' || p.tag == 'Felicitación').toList();
    }
    return _posts;
  }

  void _openCreatePostDialog() {
    final textController = TextEditingController();
    String selectedTag = 'Comentario';
    File? selectedPhoto;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(dialogContext).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Publicar en la Comunidad',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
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

                    // Tipo de Publicación
                    Text(
                      'Tipo de publicación:',
                      style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        'Comentario',
                        'Punto Crítico',
                        'Aviso Vecinal',
                        'Felicitación',
                      ].map((t) {
                        final isSel = selectedTag == t;
                        return ChoiceChip(
                          label: Text(t, style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.w600)),
                          selected: isSel,
                          selectedColor: AppColors.accent,
                          labelStyle: TextStyle(color: isSel ? AppColors.accentText : AppColors.textSecondary),
                          onSelected: (val) {
                            if (val) setModalState(() => selectedTag = t);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    // Campo de Texto
                    TextField(
                      controller: textController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: 'Comparte un aviso, comentario o reporte sobre el recojo en tu calle...',
                        hintStyle: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.textSecondary),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: AppColors.background,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Foto opcional adjunta
                    if (selectedPhoto != null)
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(selectedPhoto!, height: 120, width: double.infinity, fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => setModalState(() => selectedPhoto = null),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                child: const Icon(Icons.close, size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: () async {
                          final img = await _picker.pickImage(source: ImageSource.camera, maxWidth: 1024, maxHeight: 1024, imageQuality: 80);
                          if (img != null) {
                            setModalState(() => selectedPhoto = File(img.path));
                          }
                        },
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: Text('Adjuntar foto del lugar', style: GoogleFonts.poppins(fontSize: 12.5)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    const SizedBox(height: 18),

                    // Botón Publicar
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                final text = textController.text.trim();
                                if (text.isEmpty) return;

                                setModalState(() => isSubmitting = true);

                                final userName = SessionStorage.user?['nombre_completo']?.toString() ??
                                    '${SessionStorage.user?['nombres'] ?? 'Vecino'} ${SessionStorage.user?['apellidos'] ?? 'EcoRutas'}'.trim();

                                Color tColor = AppColors.primary;
                                if (selectedTag == 'Punto Crítico') tColor = const Color(0xFFDC2626);
                                if (selectedTag == 'Aviso Vecinal') tColor = const Color(0xFFD97706);
                                if (selectedTag == 'Felicitación') tColor = const Color(0xFF16A34A);

                                CommunityPost newPost = CommunityPost(
                                  id: DateTime.now().millisecondsSinceEpoch,
                                  author: userName,
                                  text: text,
                                  time: 'Hace un momento',
                                  tag: selectedTag,
                                  tagColor: tColor,
                                  photoPath: selectedPhoto?.path,
                                );

                                // Sincronizar con API
                                try {
                                  if (selectedPhoto != null && await selectedPhoto!.exists()) {
                                    final res = await ApiClient.postMultipart(
                                      ApiConfig.citizenCommunity,
                                      fields: {
                                        'contenido': text,
                                        'tipo': selectedTag,
                                        'autor_nombre': userName,
                                      },
                                      fileField: 'foto',
                                      file: selectedPhoto,
                                    );
                                    if (res['data'] is Map<String, dynamic>) {
                                      newPost = CommunityPost.fromJson(res['data'] as Map<String, dynamic>);
                                    }
                                  } else {
                                    final res = await ApiClient.post(
                                      ApiConfig.citizenCommunity,
                                      body: {
                                        'contenido': text,
                                        'tipo': selectedTag,
                                        'autor_nombre': userName,
                                      },
                                    );
                                    if (res['data'] is Map<String, dynamic>) {
                                      newPost = CommunityPost.fromJson(res['data'] as Map<String, dynamic>);
                                    }
                                  }

                                  if (mounted) {
                                    setState(() {
                                      _posts.insert(0, newPost);
                                    });
                                  }

                                  if (dialogContext.mounted) {
                                    Navigator.of(ctx).pop();
                                  }

                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Publicación compartida con los vecinos', style: GoogleFonts.poppins()),
                                        backgroundColor: AppColors.primary,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (dialogContext.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Error al publicar en el servidor: $e', style: GoogleFonts.poppins()),
                                        backgroundColor: const Color(0xFFDC2626),
                                      ),
                                    );
                                  }
                                } finally {
                                  if (dialogContext.mounted) {
                                    setModalState(() => isSubmitting = false);
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: isSubmitting
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : Text(
                                'Publicar en mi sector',
                                style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final zone = widget.zoneName ?? 'Mi Sector Asignado';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: _fetchPosts,
        color: AppColors.primary,
        child: Column(
          children: [
            // Banner de Cabecera de Comunidad
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Comunidad de Vecinos',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Sector: $zone',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: _openCreatePostDialog,
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: Text('Aportar', style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),

            // Selector de Alcance: Mi Sector vs Todo el Distrito
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        if (!_onlyMySector) {
                          setState(() => _onlyMySector = true);
                          _fetchPosts();
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _onlyMySector ? AppColors.primary : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _onlyMySector ? AppColors.primary : AppColors.border,
                          ),
                          boxShadow: _onlyMySector ? AppStyles.cardShadow : null,
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.location_on,
                              size: 14,
                              color: _onlyMySector ? Colors.white : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Mi Sector',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _onlyMySector ? Colors.white : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        if (_onlyMySector) {
                          setState(() => _onlyMySector = false);
                          _fetchPosts();
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: !_onlyMySector ? AppColors.primary : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: !_onlyMySector ? AppColors.primary : AppColors.border,
                          ),
                          boxShadow: !_onlyMySector ? AppStyles.cardShadow : null,
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.public,
                              size: 14,
                              color: !_onlyMySector ? Colors.white : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Todo el Distrito',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: !_onlyMySector ? Colors.white : AppColors.textSecondary,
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

            // Filtros tipo Chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: ['Todos', 'Puntos Críticos', 'Avisos'].map((f) {
                  final isSel = _selectedFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: FilterChip(
                      label: Text(f, style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.w600)),
                      selected: isSel,
                      selectedColor: AppColors.accent,
                      labelStyle: TextStyle(color: isSel ? AppColors.accentText : AppColors.textSecondary),
                      onSelected: (_) => setState(() => _selectedFilter = f),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                  );
                }).toList(),
              ),
            ),

            // Listado de Publicaciones o Estado Vacío
            Expanded(
              child: _isLoading && _posts.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : _filteredPosts.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(32.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(22),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFDCFCE7),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.forum_outlined, size: 48, color: Color(0xFF166534)),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  'Sin comentarios en tu comunidad aún',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Comparte novedades con tus vecinos, reporta puntos críticos o envía avisos sobre el servicio de limpieza pública en $zone.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                ElevatedButton.icon(
                                  onPressed: _openCreatePostDialog,
                                  icon: const Icon(Icons.edit_note_rounded, size: 20),
                                  label: Text(
                                    'Crear primera publicación',
                                    style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: _filteredPosts.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final post = _filteredPosts[index];
                            final isNetworkPhoto = post.photoPath != null && post.photoPath!.startsWith('http');
                            final isLocalPhoto = post.photoPath != null && !isNetworkPhoto;

                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: AppColors.border),
                                boxShadow: AppStyles.cardShadow,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Autor + Tiempo + Tag
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 15,
                                            backgroundColor: AppColors.secondaryLight,
                                            child: Text(
                                              post.author.isNotEmpty ? post.author[0].toUpperCase() : 'V',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.primaryDark,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                post.author,
                                                style: GoogleFonts.poppins(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              Text(
                                                post.zona != null ? '${post.time} • ${post.zona}' : post.time,
                                                style: GoogleFonts.poppins(
                                                  fontSize: 11,
                                                  color: AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: post.tagColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          post.tag,
                                          style: GoogleFonts.poppins(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: post.tagColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 10),

                                  // Texto
                                  Text(
                                    post.text,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      color: AppColors.textPrimary,
                                      height: 1.4,
                                    ),
                                  ),

                                  // Foto si existe
                                  if (post.photoPath != null) ...[
                                    const SizedBox(height: 10),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: isNetworkPhoto
                                          ? Image.network(
                                              post.photoPath!,
                                              height: 160,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                            )
                                          : (isLocalPhoto && File(post.photoPath!).existsSync()
                                              ? Image.file(
                                                  File(post.photoPath!),
                                                  height: 160,
                                                  width: double.infinity,
                                                  fit: BoxFit.cover,
                                                )
                                              : const SizedBox.shrink()),
                                    ),
                                  ],

                                  const SizedBox(height: 10),
                                  const Divider(height: 1, color: AppColors.border),
                                  const SizedBox(height: 6),

                                  // Botón de Apoyo / Like
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      InkWell(
                                        onTap: () async {
                                          setState(() {
                                            post.isLiked = !post.isLiked;
                                            post.likes += post.isLiked ? 1 : -1;
                                          });

                                          if (post.id > 0) {
                                            try {
                                              await ApiClient.post(ApiConfig.citizenCommunityLike(post.id));
                                            } catch (_) {}
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(8),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                          child: Row(
                                            children: [
                                              Icon(
                                                post.isLiked ? Icons.thumb_up_alt : Icons.thumb_up_alt_outlined,
                                                size: 16,
                                                color: post.isLiked ? AppColors.primary : AppColors.textSecondary,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '${post.likes} apoyos',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: post.isLiked ? AppColors.primary : AppColors.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Text(
                                        'Zona verificada',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
