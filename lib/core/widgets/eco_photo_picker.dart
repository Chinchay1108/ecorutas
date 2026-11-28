import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

enum _PhotoSource { camera, gallery, files }

Future<File?> pickEcoPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<_PhotoSource>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(sheetContext, _PhotoSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de Fotos'),
            onTap: () => Navigator.pop(sheetContext, _PhotoSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.folder_open_outlined),
            title: const Text('Elegir de Archivos'),
            onTap: () => Navigator.pop(sheetContext, _PhotoSource.files),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;

  try {
    final XFile? image;
    if (source == _PhotoSource.files) {
      image = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Imágenes',
            extensions: ['jpg', 'jpeg', 'png', 'webp', 'heic', 'heif'],
            mimeTypes: [
              'image/jpeg',
              'image/png',
              'image/webp',
              'image/heic',
              'image/heif',
            ],
            uniformTypeIdentifiers: [
              'public.jpeg',
              'public.png',
              'org.webmproject.webp',
              'public.heic',
              'public.heif',
            ],
          ),
        ],
      );
    } else {
      image = await ImagePicker().pickImage(
        source: source == _PhotoSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
        requestFullMetadata: false,
      );
    }
    if (image == null) return null;
    if (await image.length() <= 10 * 1024 * 1024) return File(image.path);
    if (context.mounted) {
      await _showPhotoError(context, 'Elige una imagen de hasta 10 MB.');
    }
  } on PlatformException catch (error) {
    final message = switch (error.code) {
      'camera_access_denied' || 'camera_access_denied_without_prompt' =>
        'Permite el acceso a la cámara para EcoRutas en Ajustes o selecciona una imagen de Fotos o Archivos.',
      'camera_access_restricted' =>
        'El acceso a la cámara está restringido en este dispositivo. Puedes elegir una imagen de Fotos o Archivos.',
      'camera_unavailable' || 'no_available_camera' =>
        'La cámara no está disponible. Prueba con Fotos o Archivos.',
      'photo_access_denied' || 'photo_access_restricted' =>
        'Revisa el acceso a Fotos para EcoRutas en Ajustes o selecciona una imagen de Archivos.',
      _ => 'No se pudo abrir la imagen. Elige otra o vuelve a intentarlo.',
    };
    if (context.mounted) await _showPhotoError(context, message);
  } catch (_) {
    if (context.mounted) {
      await _showPhotoError(
        context,
        'No se pudo abrir la imagen. Elige otra o vuelve a intentarlo.',
      );
    }
  }
  return null;
}

Future<void> _showPhotoError(BuildContext context, String message) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}
