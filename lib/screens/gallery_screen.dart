import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/saved_photo.dart';
import '../services/photo_storage_service.dart';
import 'photo_detail_screen.dart';

/// Displays all captured AR photos with AR object tags and embedded GPS badges.
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({
    super.key,
    required this.photos,
    required this.isLoading,
    required this.storageService,
    required this.onRefresh,
    required this.onDeletePhoto,
    required this.onGoToCamera,
  });

  final List<SavedPhoto> photos;
  final bool isLoading;
  final PhotoStorageService storageService;
  final Future<void> Function() onRefresh;
  final Future<void> Function(SavedPhoto photo) onDeletePhoto;
  final VoidCallback onGoToCamera;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Galería AR'),
        actions: [
          IconButton(
            tooltip: 'Actualizar galería',
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: isLoading && photos.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : photos.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.view_in_ar,
                          size: 64,
                          color: scheme.primary.withValues(alpha: 0.75),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Aún no tienes fotos con AR',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Coloca un cubo 3D, planeta Saturno, pin GPS, gafas cyber o cualquier objeto AR sobre la cámara y captura tu foto.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: onGoToCamera,
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Abrir Cámara AR'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: onRefresh,
                  child: GridView.builder(
                    padding: const EdgeInsets.all(14),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.76,
                        ),
                    itemCount: photos.length,
                    itemBuilder: (context, index) {
                      final photo = photos[index];
                      return _ArPhotoCard(
                        photo: photo,
                        storageService: storageService,
                        onTap: () async {
                          final deleted = await Navigator.of(context)
                              .push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => PhotoDetailScreen(
                                    photo: photo,
                                    storageService: storageService,
                                    onDelete: onDeletePhoto,
                                  ),
                                ),
                              );
                          if (deleted == true) {
                            await onRefresh();
                          }
                        },
                      );
                    },
                  ),
                ),
    );
  }
}

class _ArPhotoCard extends StatelessWidget {
  const _ArPhotoCard({
    required this.photo,
    required this.storageService,
    required this.onTap,
  });

  final SavedPhoto photo;
  final PhotoStorageService storageService;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gps = photo.exif.gps;
    final arObjs = photo.exif.arObjects;
    final arBadge = arObjs.isEmpty
        ? 'Sin AR'
        : (arObjs.length == 1
              ? arObjs.first
              : '${arObjs.first} +${arObjs.length - 1}');
    final dateFmt = DateFormat('dd/MM HH:mm');

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            storageService.buildPhotoImage(
              photo,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: scheme.surfaceContainerHighest,
                child: const Icon(Icons.broken_image_outlined, size: 36),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF00E5FF).withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.view_in_ar,
                      size: 12,
                      color: Color(0xFF00E5FF),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      arBadge,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 24, 10, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.86),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          gps != null ? Icons.location_on : Icons.location_off,
                          size: 14,
                          color: gps != null
                              ? const Color(0xFF34D399)
                              : Colors.white54,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            gps != null ? gps.formattedShort : 'Sin GPS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateFmt.format(photo.lastModified),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 10,
                      ),
                    ),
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
