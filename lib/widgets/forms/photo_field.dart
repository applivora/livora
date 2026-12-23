import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:buddy/services/firebase_storage_service.dart';

class _Photo {
  final XFile? file;
  String? url;
  bool failed = false;
  _Photo({this.file, this.url});
}

/// Photos of a form. Each one uploads on its own and can be retried.
class PhotoUploads extends ChangeNotifier {
  final int max;
  final List<_Photo> _photos = [];
  bool _disposed = false;

  PhotoUploads({required this.max});

  List<String> get urls => [
    for (final p in _photos)
      if (p.url != null) p.url!,
  ];
  bool get uploading => _photos.any((p) => p.url == null && !p.failed);
  bool get hasFailed => _photos.any((p) => p.failed);
  int get free => max - _photos.length;

  void restore(Iterable<String> urls) {
    _photos
      ..clear()
      ..addAll(urls.take(max).map((u) => _Photo(url: u)));
    notifyListeners();
  }

  void add(Iterable<XFile> files) {
    for (final file in files.take(free).toList()) {
      final photo = _Photo(file: file);
      _photos.add(photo);
      _upload(photo);
    }
    notifyListeners();
  }

  Future<void> _upload(_Photo photo) async {
    photo.failed = false;
    try {
      photo.url = await FirebaseStorageService.uploadImage(
        kIsWeb ? photo.file : photo.file!.path,
      );
    } catch (e) {
      debugPrint('Photo upload failed: $e');
      photo.failed = true;
    }
    if (!_disposed) notifyListeners();
  }

  void _retry(_Photo photo) {
    _upload(photo);
    notifyListeners();
  }

  void _remove(_Photo photo) {
    _photos.remove(photo);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class PhotoField extends StatelessWidget {
  final PhotoUploads photos;
  final String title;
  final String? helper;
  final String? error;

  const PhotoField({
    super.key,
    required this.photos,
    required this.title,
    this.helper,
    this.error,
  });

  Future<void> _pick(BuildContext context, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picker = ImagePicker();
      if (source == ImageSource.gallery && photos.free > 1) {
        photos.add(
          await picker.pickMultiImage(
            imageQuality: 85,
            maxWidth: 1920,
            maxHeight: 1920,
          ),
        );
      } else {
        final file = await picker.pickImage(
          source: source,
          imageQuality: 85,
          maxWidth: 1920,
          maxHeight: 1920,
        );
        if (file != null) photos.add([file]);
      }
    } catch (e) {
      debugPrint('Could not pick photo: $e');
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open your photos.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: photos,
    builder: (context, _) {
      final t = context.tokens;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: t.heading),
          if (helper != null) Text(helper!, style: t.label),
          const SizedBox(height: LivoraTokens.space8),
          if (photos._photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: LivoraTokens.space8),
              child: Wrap(
                spacing: LivoraTokens.space8,
                runSpacing: LivoraTokens.space8,
                children: [for (final p in photos._photos) _tile(context, p)],
              ),
            ),
          if (photos.free > 0)
            Wrap(
              spacing: LivoraTokens.space8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _pick(context, ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                  style: _buttonStyle(t),
                ),
                if (!kIsWeb)
                  OutlinedButton.icon(
                    onPressed: () => _pick(context, ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Camera'),
                    style: _buttonStyle(t),
                  ),
              ],
            ),
          if (error != null)
            Text(error!, style: t.label.copyWith(color: t.danger)),
        ],
      );
    },
  );

  ButtonStyle _buttonStyle(LivoraTokens t) => OutlinedButton.styleFrom(
    foregroundColor: t.primaryText,
    side: BorderSide(color: t.border),
    minimumSize: const Size(LivoraTokens.minTouch, LivoraTokens.minTouch),
    shape: const StadiumBorder(),
  );

  Widget _tile(BuildContext context, _Photo photo) {
    final t = context.tokens;
    return SizedBox(
      width: 96,
      height: 96,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(LivoraTokens.radiusInput),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: t.surface),
            if (photo.url != null)
              CachedNetworkImage(imageUrl: photo.url!, fit: BoxFit.cover)
            else if (photo.failed)
              TextButton.icon(
                onPressed: () => photos._retry(photo),
                icon: Icon(Icons.refresh, color: t.danger),
                label: Text('Retry', style: t.label.copyWith(color: t.danger)),
              )
            else
              const Center(child: CircularProgressIndicator()),
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: 'Remove photo',
                onPressed: () => photos._remove(photo),
                icon: CircleAvatar(
                  radius: 12,
                  backgroundColor: t.bg,
                  child: Icon(Icons.close, size: 16, color: t.textPrimary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
