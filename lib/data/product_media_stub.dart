import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'product_media.dart';

ProductMedia createProductMedia() => _UnavailableMedia();

class _UnavailableMedia implements ProductMedia {
  @override
  Future<List<String>> photos() async => [];
  @override
  Future<String> save(Uint8List jpeg) async =>
      throw UnsupportedError('Local gallery unavailable.');
  @override
  Future<ImageProvider?> image(String reference) async => null;
  @override
  Future<List<String>> cameras() async =>
      throw UnsupportedError('USB camera capture requires Linux.');
  @override
  Stream<Uint8List> preview(String camera) => const Stream.empty();
}
