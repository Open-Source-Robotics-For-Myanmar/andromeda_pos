import 'package:material_ui/material_ui.dart';

import '../data/product_media.dart';

class ProductPhoto extends StatelessWidget {
  const ProductPhoto(this.reference, {this.size, this.media, super.key});
  final String reference;
  final double? size;
  final ProductMedia? media;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          reference.isEmpty
              ? Icons.add_photo_alternate_outlined
              : Icons.broken_image_outlined,
        ),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: reference.isEmpty
            ? placeholder
            : FutureBuilder<ImageProvider?>(
                key: ValueKey('image-$reference'),
                future: (media ?? productMedia).image(reference),
                builder: (context, snapshot) {
                  final image = snapshot.data;
                  if (image == null) return placeholder;
                  return Image(
                    image: ResizeImage.resizeIfNeeded(
                      size == null
                          ? null
                          : (size! * MediaQuery.devicePixelRatioOf(context))
                                .ceil(),
                      null,
                      image,
                    ),
                    fit: size == null ? BoxFit.contain : BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  );
                },
              ),
      ),
    );
  }
}
