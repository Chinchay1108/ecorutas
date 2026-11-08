import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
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
    this.likes = 0,
    this.isLiked = false,
  });
}

class CitizenCommunityTab extends StatefulWidget {
  final String? zoneName;

  const CitizenCommunityTab({super.key, this.zoneName});

  @override
  State<CitizenCommunityTab> createState() => _CitizenCommunityTabState();
}

class _CitizenCommunityTabState extends State<CitizenCommunityTab> {
  String _selectedFilter = 'Todos'; // 'Todos', 'Puntos Críticos', 'Avisos'
  final ImagePicker _picker = ImagePicker();

  // Publicaciones de la comunidad (inicia vacía en producción)
  final List<CommunityPost> _posts = [];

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
                                child: const Icon(Icons.close, color: Colors.white, size: 16),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: () async {
                          final XFile? img = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 75);
                          if (img != null) {
                            setModalState(() => selectedPhoto = File(img.path));
                          }
                        },
                        icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                        label: Text('Adjuntar foto opcional', style: GoogleFonts.poppins(fontSize: 12)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primaryDark,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),

                    const SizedBox(height: 18),

                    // Botón Publicar
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: () {
                          if (textController.text.trim().isEmpty) return;
                          final userName = SessionStorage.user?['nombre_completo']?.toString() ?? 'Vecino EcoRutas';

                          Color tColor = AppColors.primary;
                          if (selectedTag == 'Punto Crítico') tColor = const Color(0xFFDC2626);
                          if (selectedTag == 'Aviso Vecinal') tColor = const Color(0xFFD97706);
                          if (selectedTag == 'Felicitación') tColor = const Color(0xFF16A34A);

                          setState(() {
                            _posts.insert(
                              0,
                              CommunityPost(
                                id: DateTime.now().millisecondsSinceEpoch,
                                author: userName,
                                text: textController.text.trim(),
                                time: 'Hace un momento',
                                tag: selectedTag,
                                tagColor: tColor,
                                photoPath: selectedPhoto?.path,
                              ),
                            );
                          });

                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Publicación compartida con los vecinos', style: GoogleFonts.poppins()),
                              backgroundColor: AppColors.primary,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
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
      body: Column(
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
            child: _filteredPosts.isEmpty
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
                                    post.time,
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
                          child: Image.file(
                            File(post.photoPath!),
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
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
                            onTap: () {
                              setState(() {
                                post.isLiked = !post.isLiked;
                                post.likes += post.isLiked ? 1 : -1;
                              });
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
    );
  }
}
