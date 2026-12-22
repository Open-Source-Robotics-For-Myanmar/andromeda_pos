import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'product_media_stub.dart'
    if (dart.library.io) 'product_media_io.dart'
    as platform;

final productMedia = platform.createProductMedia();

abstract interface class ProductMedia {
  Future<List<String>> photos();
  Future<String> save(Uint8List jpeg);
  Future<ImageProvider?> image(String reference);
  Future<List<String>> cameras();
  Stream<Uint8List> preview(String camera);
}

abstract interface class DeletableProductMedia {
  Future<void> deletePhoto(String reference);
}
