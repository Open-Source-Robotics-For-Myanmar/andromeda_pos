import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:andromeda_pos/data/product_media.dart';
import 'package:andromeda_pos/screens/gallery_page.dart';
import 'package:andromeda_pos/data/json_pos_repository.dart';
import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/products_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:andromeda_pos/widgets/floating_keyboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

class _TestCamera implements ProductMedia, DeletableProductMedia {
  final frame = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVQYV2NgAAIAAAUAAarVyFEAAAAASUVORK5CYII=',
  );
  final saved = <String>[];
  @override
  Future<void> deletePhoto(String reference) async {
    saved.remove(reference);
  }

  bool connected = false;
  bool streaming = false;
  @override
  Future<List<String>> photos() async => saved;
  @override
  Future<List<String>> cameras() async => connected ? ['/dev/video0'] : [];
  @override
  Future<ImageProvider?> image(String reference) async => MemoryImage(frame);
  @override
  Stream<Uint8List> preview(String camera) {
    final stream = StreamController<Uint8List>(
      onCancel: () {
        streaming = false;
      },
    );
    streaming = true;
    stream.add(frame);
    return stream.stream;
  }

  @override
  Future<String> save(Uint8List jpeg) async {
    expect(jpeg, frame);
    saved.add('gallery/photo${saved.length}.jpg');
    return saved.last;
  }
}

void main() {
  testWidgets(
    'product dialog creates and selects a missing category and brand inline',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final service = PosService(
        await createMemoryRepository(),
        userId: 'owner',
        userName: 'Owner',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(compact: true),
          home: Scaffold(
            body: ProductsPage(service: service, onDataChanged: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-product-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('product-category')), findsOneWidget);
      expect(find.byKey(const Key('add-brand-in-product')), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key('add-brand-in-product')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('add-category-in-product')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('quick-category-name')),
        'Snacks',
      );
      await tester.tap(find.byKey(const Key('save-inline-entity')));
      await tester.pumpAndSettle();
      final category = (await service.categories()).single;
      expect(category.name, 'Snacks');
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('product-category')),
            )
            .initialValue,
        category.id,
      );

      await tester.tap(find.byKey(const Key('add-brand-in-product')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('quick-brand-name')),
        'Maker',
      );
      await tester.tap(find.byKey(const Key('save-inline-entity')));
      await tester.pumpAndSettle();
      final brand = (await service.brands()).single;
      expect(brand.categoryId, category.id);
      final brandField = find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButtonFormField<String> &&
            widget.key.toString().contains('product-brand-'),
      );
      expect(
        tester.widget<DropdownButtonFormField<String>>(brandField).initialValue,
        brand.id,
      );

      await tester.enterText(
        find.byKey(const Key('product-name')),
        'Inline product',
      );
      await tester.enterText(
        find.byKey(const Key('product-actual-price')),
        '1',
      );
      await tester.enterText(find.byKey(const Key('product-sale-price')), '2');
      await tester.tap(find.byKey(const Key('save-product-button')));
      await tester.pumpAndSettle();
      final product = (await service.products()).single;
      expect(product.name, 'Inline product');
      expect(product.categoryIds, [category.id]);
      expect(product.brandId, brand.id);
    },
  );

  testWidgets(
    'Gallery can retry after a webcam is connected and show the saved picture',
    (tester) async {
      final camera = _TestCamera();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: Scaffold(body: GalleryPage(media: camera)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gallery-camera')));
      await tester.pumpAndSettle();
      expect(find.textContaining('No camera found'), findsOneWidget);
      camera.connected = true;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(camera.streaming, isTrue);
      await tester.tap(find.byKey(const Key('capture-photo')));
      await tester.pumpAndSettle();
      expect(camera.streaming, isFalse);
      expect(find.byKey(ValueKey(camera.saved.single)), findsOneWidget);
      await tester.tap(find.byTooltip('Delete photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(camera.saved, hasLength(1));
      await tester.tap(find.byTooltip('Delete photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(camera.saved, isEmpty);
      expect(find.text('No photos yet'), findsOneWidget);
    },
  );

  testWidgets(
    'camera attaches a photo on edit and Gallery reuses it after removal',
    (tester) async {
      final camera = _TestCamera()..connected = true;
      final service = PosService(
        await createMemoryRepository(),
        userId: 'u',
        userName: 'Owner',
      );
      final category = await service.saveCategory(name: 'Drinks');
      final brand = await service.saveBrand(
        name: 'Maker',
        categoryId: category.id,
      );
      await service.saveProduct(
        categoryIds: [category.id],
        brandId: brand.id,
        name: 'Tea',
        actualPrice: 12,
        salePrice: 32,
        unit: 'cup',
        initialStock: 10,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildPosTheme(),
          home: Scaffold(
            body: ProductsPage(
              service: service,
              media: camera,
              onDataChanged: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final edit = find.byTooltip('Edit product');
      final save = find.byKey(const Key('save-product-button'));
      await tap(edit);
      await tap(find.byKey(const Key('product-camera')));
      await tap(find.byKey(const Key('capture-photo')));
      await tap(save);
      expect((await service.products()).single.photo, camera.saved.single);
      await tap(edit);
      await tap(find.byTooltip('Remove photo'));
      await tap(save);
      expect((await service.products()).single.photo, isEmpty);
      await tap(edit);
      await tap(find.byKey(const Key('product-gallery')));
      await tap(find.byKey(ValueKey(camera.saved.single)));
      await tap(save);
      final product = (await service.products()).single;
      expect(product.photo, camera.saved.single);
      expect(product.totalStock, 10);
    },
  );

  testWidgets('product form saves on a 1024x600 terminal and survives reopen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final storage = MemoryJsonStorage();
    Future<PosService> reopen() async => PosService(
      await JsonPosRepository.open(storage),
      userId: 'owner',
      userName: 'Owner',
    );
    final service = await reopen();
    await service
        .saveCategory(name: "Drinks")
        .then((c) => service.saveBrand(name: "Maker", categoryId: c.id));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        builder: (context, child) => FloatingKeyboardHost(child: child!),
        home: Scaffold(
          body: ProductsPage(service: service, onDataChanged: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-product-button')));
    await tester.pumpAndSettle();
    for (final entry in {
      'name': 'ကော်ဖီ',
      'actual-price': '800',
      'sale-price': '၁,၂၀၀',
      'initial-stock': '၁၂',
    }.entries) {
      await tester.tap(find.byKey(Key('product-${entry.key}')));
      await tester.pumpAndSettle();
      if (entry.key != 'name') {
        expect(find.byKey(const Key('number-key-1')), findsOneWidget);
      }
      await tester.enterText(
        find.byKey(Key('product-${entry.key}')),
        entry.value,
      );
      await tester.pumpAndSettle();
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final categoryPicker = find.byKey(const Key('product-category'));
    await tester.ensureVisible(categoryPicker);
    await tester.tap(categoryPicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drinks').last);
    await tester.pumpAndSettle();
    final brandPicker = find.byWidgetPredicate(
      (w) =>
          w is DropdownButtonFormField<String> &&
          w.key.toString().contains('product-brand-'),
    );
    await tester.ensureVisible(brandPicker);
    await tester.tap(brandPicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maker').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-product-button')));
    await tester.pumpAndSettle();
    expect(find.text('ကော်ဖီ'), findsOneWidget);
    final saved = (await (await reopen()).products()).single;
    expect(saved.salePrice, 1200);
    expect(saved.totalStock, 12);
  });
}
