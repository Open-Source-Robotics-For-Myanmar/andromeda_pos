import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'database_factory_io.dart';
import 'json_pos_repository.dart';
import 'product_media.dart';

ProductMedia createProductMedia() => LocalProductMedia();

class LocalProductMedia implements ProductMedia, DeletableProductMedia {
  LocalProductMedia({this.dataDirectory});
  final String? dataDirectory;
  late final Future<String> _base = dataDirectory == null
      ? posDataDirectory()
      : Future.value(dataDirectory!);

  static final _photo = RegExp(r'^gallery/[a-zA-Z0-9_-]+\.jpg$');
  static final _camera = RegExp(r'^/dev/video[0-9]+$');

  @override
  Future<void> deletePhoto(String reference) async {
    if (!_photo.hasMatch(reference)) throw ArgumentError.value(reference);
    final file = File('${await _base}/$reference');
    await FileImage(file).evict();
    if (await FileSystemEntity.type(file.path, followLinks: false) ==
        FileSystemEntityType.file) {
      await file.delete();
    }
  }

  @override
  Future<List<String>> photos() async {
    final directory = Directory('${await _base}/gallery');
    if (!await directory.exists()) return [];
    final photos = <String>[];
    await for (final file in directory.list(followLinks: false)) {
      final reference = 'gallery/${file.uri.pathSegments.last}';
      if (file is File && _photo.hasMatch(reference)) photos.add(reference);
    }
    return photos..sort((a, b) => b.compareTo(a));
  }

  @override
  Future<String> save(Uint8List jpeg) async {
    final reference = 'gallery/${newDocumentId()}.jpg';
    final file = File('${await _base}/$reference');
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    try {
      await temp.writeAsBytes(jpeg, flush: true);
      await temp.rename(file.path);
      return reference;
    } on FileSystemException {
      if (await temp.exists()) await temp.delete();
      rethrow;
    }
  }

  @override
  Future<ImageProvider?> image(String reference) async {
    if (!_photo.hasMatch(reference)) return null;
    return FileImage(File('${await _base}/$reference'));
  }

  @override
  Future<List<String>> cameras() async {
    if (!Platform.isLinux) {
      throw UnsupportedError('USB camera capture requires Linux.');
    }
    final devices = <String>[];
    final usb = <String>[];
    await for (final device in Directory('/dev').list(followLinks: false)) {
      if (!_camera.hasMatch(device.path)) continue;
      final name = device.uri.pathSegments.last;
      try {
        final path = await Directory('/sys/class/video4linux/$name')
            .resolveSymbolicLinks();
        if (path.contains('/usb')) {
          usb.add(device.path);
          continue;
        }
      } on FileSystemException {
        // Some embedded systems expose the video nodes without sysfs.
      }
      devices.add(device.path);
    }
    int index(String path) => int.parse(path.substring('/dev/video'.length));
    int compare(String a, String b) => index(a).compareTo(index(b));
    usb.sort(compare);
    devices.sort(compare);
    return [...usb, ...devices];
  }

  @override
  Stream<Uint8List> preview(String camera) {
    if (!_camera.hasMatch(camera)) throw ArgumentError.value(camera);
    return cameraFrames(['v4l2src', 'device=$camera']);
  }
}

// The preview and the shutter share one device handle. Cancel even if a
// disconnected V4L2 device never produces its next frame.
Stream<Uint8List> cameraFrames(List<String> source) {
  late StreamController<Uint8List> frames;
  Process? process;
  bool cancelled = false;
  void stop() {
    cancelled = true;
    process?.kill(ProcessSignal.sigkill);
  }

  Future<void> start() async {
    try {
      final child = await Process.start('gst-launch-1.0', [
        '-q',
        ...source,
        '!',
        'video/x-raw;image/jpeg',
        '!',
        'decodebin',
        '!',
        'videorate',
        'drop-only=true',
        '!',
        'video/x-raw,framerate=6/1',
        '!',
        'videoconvert',
        '!',
        'videoscale',
        '!',
        'video/x-raw,pixel-aspect-ratio=1/1',
        '!',
        'jpegenc',
        'quality=95',
        '!',
        'fdsink',
        'fd=1',
        'sync=false',
      ]);
      process = child;
      if (cancelled) stop();
      var message = '';
      final errors = child.stderr
          .transform(const Utf8Decoder(allowMalformed: true))
          .forEach((chunk) {
            if (message.length < 300) message += chunk;
          });
      await for (final frame in jpegFrames(child.stdout)) {
        if (cancelled) break;
        frames.add(frame);
      }
      final code = await child.exitCode;
      await errors;
      if (!cancelled && code != 0) {
        throw Exception(
          message.trim().isEmpty ? 'Camera stopped.' : message.trim(),
        );
      }
    } on ProcessException {
      if (!cancelled) {
        frames.addError(
          Exception(
            'Install GStreamer tools and the base and good plugins on the POS device.',
          ),
        );
      }
    } catch (error) {
      if (!cancelled) frames.addError(error);
    } finally {
      stop();
      await frames.close();
    }
  }

  frames = StreamController(onListen: start, onCancel: stop);
  return frames.stream.timeout(
    const Duration(seconds: 8),
    onTimeout: (sink) {
      stop();
      sink.addError(TimeoutException('No camera frames received.'));
      sink.close();
    },
  );
}

// The camera pipeline emits consecutive JPEG images. End markers may span pipe reads.
Stream<Uint8List> jpegFrames(Stream<List<int>> bytes) async* {
  final frame = BytesBuilder(copy: false);
  var previous = -1;
  await for (final chunk in bytes) {
    var start = 0;
    for (var i = 0; i < chunk.length; i++) {
      if (previous == 0xff && chunk[i] == 0xd9) {
        frame.add(chunk.sublist(start, i + 1));
        final jpeg = frame.takeBytes();
        if (jpeg.length >= 4 && jpeg[0] == 0xff && jpeg[1] == 0xd8) yield jpeg;
        start = i + 1;
      }
      previous = chunk[i];
    }
    if (start < chunk.length) frame.add(chunk.sublist(start));
    if (frame.length > 8 * 1024 * 1024) {
      throw const FormatException('Invalid camera frame.');
    }
  }
}
