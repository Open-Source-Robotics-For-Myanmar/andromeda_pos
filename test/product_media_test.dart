import 'dart:io';
import 'dart:typed_data';

import 'package:andromeda_pos/data/product_media_io.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      expect(() => reopened.preview('/dev/random'), throwsArgumentError);
    },
  );

  test(
    'GStreamer test source produces live JPEG frames without a webcam',
    () async {
      final images = await cameraFrames(['videotestsrc', 'num-buffers=25'])
          .toList();
      expect(images.length, greaterThan(1));
      expect(images.first.take(2), [255, 216]);
      expect(images.first.length, greaterThan(100));
      expect(images.first, isNot(equals(images.last)));
    },
    skip: !File('/usr/bin/gst-launch-1.0').existsSync(),
  );
}
