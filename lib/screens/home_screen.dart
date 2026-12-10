import 'package:material_ui/material_ui.dart';

import '../models/saved_photo.dart';
import '../services/ar_overlay_renderer.dart';
import '../services/ar_sensor_service.dart';
import '../services/location_service.dart';
import '../services/photo_processor_service.dart';
import '../services/photo_storage_service.dart';
import 'ar_camera_screen.dart';
import 'gallery_screen.dart';

/// Root navigation shell switching between AR Camera and AR Photo Gallery.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.locationService = const LocationService(),
    this.sensorService = const ArSensorService(),
    this.overlayRenderer = const ArOverlayRenderer(),
    this.processorService = const PhotoProcessorService(),
    this.storageService = const PhotoStorageService(),
  });

  final LocationService locationService;
  final ArSensorService sensorService;
  final ArOverlayRenderer overlayRenderer;
  final PhotoProcessorService processorService;
  final PhotoStorageService storageService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  List<SavedPhoto> _photos = const [];
  bool _isLoadingGallery = true;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    setState(() => _isLoadingGallery = true);
    final loaded = await widget.storageService.loadSavedPhotos();
    if (!mounted) return;
    setState(() {
      _photos = loaded;
      _isLoadingGallery = false;
    });
  }

  void _handlePhotoSaved(SavedPhoto saved) {
    setState(() {
      _photos = [saved, ..._photos];
    });
  }

  Future<void> _handleDeletePhoto(SavedPhoto photo) async {
    await widget.storageService.deletePhoto(photo);
    if (!mounted) return;
    setState(() {
      _photos = _photos.where((item) => item.id != photo.id).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          ArCameraScreen(
            locationService: widget.locationService,
            sensorService: widget.sensorService,
            overlayRenderer: widget.overlayRenderer,
            processorService: widget.processorService,
            storageService: widget.storageService,
            latestPhoto: _photos.isNotEmpty ? _photos.first : null,
            onPhotoSaved: _handlePhotoSaved,
            onOpenGallery: () => setState(() => _selectedIndex = 1),
          ),
          GalleryScreen(
            photos: _photos,
            isLoading: _isLoadingGallery,
            storageService: widget.storageService,
            onRefresh: _loadPhotos,
            onDeletePhoto: _handleDeletePhoto,
            onGoToCamera: () => setState(() => _selectedIndex = 0),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 1) _loadPhotos();
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.view_in_ar_outlined),
            selectedIcon: Icon(Icons.view_in_ar),
            label: 'Cámara AR',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _photos.isNotEmpty,
              label: Text('${_photos.length}'),
              child: const Icon(Icons.photo_library_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: _photos.isNotEmpty,
              label: Text('${_photos.length}'),
              child: const Icon(Icons.photo_library),
            ),
            label: 'Galería',
          ),
        ],
      ),
    );
  }
}
