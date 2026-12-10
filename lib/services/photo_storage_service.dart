import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/saved_photo.dart';
import 'photo_processor_service.dart';
import 'storage/photo_storage_io.dart'
    if (dart.library.js_interop) 'storage/photo_storage_web.dart'
    as platform;

class SavePhotoOutcome {
  const SavePhotoOutcome({
    required this.savedPhoto,
    required this.exportedToDeviceGallery,
    this.galleryExportError,
  });

  final SavedPhoto savedPhoto;
  final bool exportedToDeviceGallery;
  final String? galleryExportError;
}

/// Multiplatform photo persistence service:
/// - Android / iOS: saves locally and exports to device Photos album `FotosAR`.
/// - Web: keeps photos in session memory and downloads standard EXIF JPEGs via Blob.
class PhotoStorageService {
  const PhotoStorageService({
    this.processor = const PhotoProcessorService(),
  });

  final PhotoProcessorService processor;

  Future<SavePhotoOutcome> saveProcessedJpeg({
    required Uint8List jpegBytes,
    required bool exportToDeviceGallery,
  }) {
    return platform.saveProcessedJpegPlatform(
      jpegBytes: jpegBytes,
      exportToDeviceGallery: exportToDeviceGallery,
      processor: processor,
    );
  }

  Future<List<SavedPhoto>> loadSavedPhotos() {
    return platform.loadSavedPhotosPlatform(processor: processor);
  }

  Future<void> deletePhoto(SavedPhoto photo) {
    return platform.deletePhotoPlatform(photo);
  }

  Future<bool> exportPhoto(SavedPhoto photo) {
    return platform.exportPhotoPlatform(photo);
  }

  Widget buildPhotoImage(
    SavedPhoto photo, {
    BoxFit fit = BoxFit.cover,
    ImageErrorWidgetBuilder? errorBuilder,
  }) {
    return platform.buildPhotoImagePlatform(
      photo,
      fit: fit,
      errorBuilder: errorBuilder,
    );
  }
}
