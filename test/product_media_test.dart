import 'dart:io';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:andromeda_pos/data/product_media_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'JPEG boundaries can cross chunks and share the same pipe read',
    () async {
      final frames = await jpegFrames(
        Stream.fromIterable([
          [255, 216, 12, 255],
          [217, 255, 216, 20, 255, 217, 255, 216],
        ]),
      ).toList();
      expect(frames, [
        [255, 216, 12, 255, 217],
        [255, 216, 20, 255, 217],
      ]);
    },
  );

  test(
    'gallery reopens, ignores partial writes and rejects unsafe references',
    () async {
      final dir = await Directory.systemTemp.createTemp('pos-media');
      addTearDown(() => dir.delete(recursive: true));
      final media = LocalProductMedia(dataDirectory: dir.path);
      expect(await media.photos(), isEmpty);
      final id = await media.save(Uint8List.fromList([255, 216, 255, 217]));
      await File('${dir.path}/gallery/failed.jpg.tmp').create();
      final reopened = LocalProductMedia(dataDirectory: dir.path);
      expect(await reopened.photos(), [id]);
      expect(await reopened.image(id), isNotNull);
      expect(await reopened.image('gallery/../other.jpg'), isNull);
      await reopened.deletePhoto(id);
      expect(await reopened.photos(), isEmpty);
      expect(await File('${dir.path}/$id').exists(), isFalse);
      expect(() => reopened.preview('/dev/random'), throwsArgumentError);
    },
  );

  test(
    'GStreamer test source produces live JPEG frames without a webcam',
    () async {
      final images = await cameraFrames([
        'videotestsrc',
        'num-buffers=25',
        '!',
        'video/x-raw,width=1280,height=720,pixel-aspect-ratio=1/1',
        '!',
        'identity',
      ]).toList();
      final codec = await ui.instantiateImageCodec(images.first);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 1280);
      expect(frame.image.height, 720);
      frame.image.dispose();
      codec.dispose();
      expect(images.length, greaterThan(1));
      expect(images.first.take(2), [255, 216]);
      expect(images.first.length, greaterThan(100));
      expect(images.first, isNot(equals(images.last)));
    },
    skip: !File('/usr/bin/gst-launch-1.0').existsSync(),
  );
}
