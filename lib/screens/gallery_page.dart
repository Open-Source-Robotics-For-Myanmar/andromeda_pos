import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/product_media.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';
import '../widgets/product_photo.dart';

Future<String?> chooseProductPhoto(BuildContext context, ProductMedia media) {
  FocusScope.of(context).unfocus();
  return showDialog<String>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 680),
        child: GalleryPage(media: media, picking: true),
      ),
    ),
  );
}

Future<String?> takeProductPhoto(BuildContext context, ProductMedia media) {
  FocusScope.of(context).unfocus();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _CameraDialog(media: media),
  );
}

class GalleryPage extends StatefulWidget {
  const GalleryPage({required this.media, this.picking = false, super.key});
  final ProductMedia media;
  final bool picking;

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  late Future<List<String>> _photos = widget.media.photos();

  Future<void> _capture() async {
    final saved = await takeProductPhoto(context, widget.media);
    if (!mounted || saved == null) return;
    if (widget.picking) {
      Navigator.of(context).pop(saved);
    } else {
      setState(() {
        _photos = widget.media.photos();
      });
    }
  }

  Future<void> _delete(String photo) async {
    final media = widget.media;
    if (media is! DeletableProductMedia) return;
    final yes = await showConfirmDialog(
      context,
      title: 'Delete photo?',
      message: 'Permanently delete this photo? Products using it will show a missing image until another photo is selected.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!yes || !mounted) return;
    try {
      await (media as DeletableProductMedia).deletePhoto(photo);
      if (mounted) {
        setState(() {
          _photos = widget.media.photos();
        });
      }
    } catch (error) {
      if (mounted) {
        showPosSnack(context, 'Cannot delete photo: $error', error: true);
      }
    }
  }

  void _open(String photo) {
    if (widget.picking) {
      Navigator.of(context).pop(photo);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Stack(
          fit: StackFit.expand,
          children: [
            ProductPhoto(photo, media: widget.media),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = useCompactLayout(context);
    return Padding(
      padding: EdgeInsets.all(compact ? 10 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (widget.picking)
                Expanded(
                  child: Text(
                    'Choose photo',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                )
              else
                const Spacer(),
              FilledButton.icon(
                key: const Key('gallery-camera'),
                onPressed: _capture,
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Camera'),
              ),
              if (widget.picking)
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          SizedBox(height: compact ? 8 : 16),
          Expanded(
            child: FutureBuilder<List<String>>(
              future: _photos,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ErrorNotice(
                    message: 'Cannot load photos: ${snapshot.error}',
                  );
                }
                final photos = snapshot.data;
                if (photos == null) return const LoadingView();
                if (photos.isEmpty) {
                  return const Center(
                    child: EmptyHint(
                      icon: Icons.photo_library_outlined,
                      title: 'No photos yet',
                      message: 'Use Camera to take your first product photo.',
                    ),
                  );
                }
                return GridView.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: compact ? 150 : 180,
                    crossAxisSpacing: compact ? 8 : 12,
                    mainAxisSpacing: compact ? 8 : 12,
                  ),
                  itemCount: photos.length,
                  itemBuilder: (context, index) {
                    final photo = photos[index];
                    return Semantics(
                      button: true,
                      label: 'Photo ${index + 1}',
                      child: GestureDetector(
                        key: ValueKey(photo),
                        onTap: () => _open(photo),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ProductPhoto(
                              photo,
                              size: compact ? 150 : 180,
                              media: widget.media,
                            ),
                            if (widget.media is DeletableProductMedia)
                              Positioned(
                                top: 2,
                                right: 2,
                                child: IconButton.filled(
                                  tooltip: 'Delete photo',
                                  onPressed: () => _delete(photo),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraDialog extends StatefulWidget {
  const _CameraDialog({required this.media});
  final ProductMedia media;
  @override
  State<_CameraDialog> createState() => _CameraDialogState();
}

class _CameraDialogState extends State<_CameraDialog> {
  List<String> _devices = [];
  String? _selected;
  Stream<Uint8List>? _frames;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    setState(() {
      _frames = null;
      _error = null;
      _devices = [];
    });
    try {
      final devices = await widget.media.cameras();
      if (!mounted) return;
      if (devices.isEmpty) {
        setState(
          () => _error = 'No camera found. Connect a USB webcam and retry.',
        );
        return;
      }
      _devices = devices;
      _select(devices.contains(_selected) ? _selected! : devices.first);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  void _select(String camera) {
    setState(() {
      _selected = camera;
      _frames = widget.media.preview(camera);
      _error = null;
    });
  }

  Future<void> _save(Uint8List frame) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _frames = null;
    });
    try {
      final reference = await widget.media.save(frame);
      if (mounted) Navigator.pop(context, reference);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Cannot save photo: $error';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = useCompactLayout(context);
    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 8 : 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 760,
          maxHeight: compact ? MediaQuery.sizeOf(context).height - 20 : 650,
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 8 : 12),
          child: StreamBuilder<Uint8List>(
            key: ObjectKey(_frames),
            stream: _frames,
            builder: (context, snapshot) {
              final stopped = snapshot.connectionState == ConnectionState.done;
              final error =
                  _error ??
                  (snapshot.hasError
                      ? 'Cannot open camera. Check device access or try another camera.\n${snapshot.error}'
                      : stopped
                      ? 'Camera disconnected.'
                      : null);
              final frame = error == null ? snapshot.data : null;
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _devices.length > 1
                            ? DropdownButton<String>(
                                isExpanded: true,
                                value: _selected,
                                items: [
                                  for (final camera in _devices)
                                    DropdownMenuItem(
                                      value: camera,
                                      child: Text(camera),
                                    ),
                                ],
                                onChanged: _saving
                                    ? null
                                    : (value) {
                                        if (value != null) _select(value);
                                      },
                              )
                            : Text(
                                'Camera',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                      ),
                      IconButton(
                        tooltip: 'Refresh cameras',
                        onPressed: _saving ? null : _scan,
                        icon: const Icon(Icons.refresh),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: error != null
                          ? SingleChildScrollView(
                              child: ErrorNotice(message: error),
                            )
                          : frame == null
                          ? const LoadingView()
                          : Image.memory(
                              frame,
                              gaplessPlayback: true,
                              fit: BoxFit.contain,
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (error != null)
                    FilledButton.icon(
                      onPressed: _scan,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    )
                  else
                    FilledButton.icon(
                      key: const Key('capture-photo'),
                      onPressed: frame == null || _saving
                          ? null
                          : () => _save(frame),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(_saving ? 'Saving…' : 'Take photo'),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
