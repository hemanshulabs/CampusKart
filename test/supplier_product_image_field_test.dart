import 'dart:typed_data';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/supplier/widgets/supplier_product_image_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('uploads picked photo and populates image URL controller', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final uploadingStates = <bool>[];
    final validPng = Uint8List.fromList([
      0x89,
      0x50,
      0x4e,
      0x47,
      0x0d,
      0x0a,
      0x1a,
      0x0a,
      0x00,
      0x00,
      0x00,
      0x0d,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1f,
      0x15,
      0xc4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0a,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9c,
      0x63,
      0x00,
      0x01,
      0x00,
      0x00,
      0x05,
      0x00,
      0x01,
      0x0d,
      0x0a,
      0x2d,
      0xb4,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4e,
      0x44,
      0xae,
      0x42,
      0x60,
      0x82,
    ]);
    var uploads = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SupplierProductImageField(
            imageUrlController: controller,
            enabled: true,
            onUploadingChanged: uploadingStates.add,
            pickPhoto: (_) async =>
                PickedProductPhoto(bytes: validPng, contentType: 'image/png'),
            uploadImage: (bytes, contentType) async {
              uploads++;
              expect(contentType, 'image/png');
              expect(bytes, validPng);
              return 'https://example.test/products/sup-1/item.png';
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Upload photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(uploads, 1);
    expect(controller.text, 'https://example.test/products/sup-1/item.png');
    expect(uploadingStates, [true, false]);
    expect(find.text('Change photo'), findsOneWidget);
    expect(find.text('Product photo uploaded.'), findsOneWidget);
  });

  testWidgets('rejects oversized image before calling upload API', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var uploads = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SupplierProductImageField(
            imageUrlController: controller,
            enabled: true,
            onUploadingChanged: (_) {},
            pickPhoto: (_) async => PickedProductPhoto(
              bytes: Uint8List(SupplierProductImageField.maxBytes + 1),
              contentType: 'image/jpeg',
            ),
            uploadImage: (_, _) async {
              uploads++;
              return 'https://example.test/never.jpg';
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Upload photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(uploads, 0);
    expect(find.text('Photo must be 5 MB or smaller.'), findsOneWidget);
  });

  testWidgets('preserves existing URL on upload error and supports removal', (
    tester,
  ) async {
    final controller = TextEditingController(
      text: 'https://example.test/products/existing.jpg',
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SupplierProductImageField(
            imageUrlController: controller,
            enabled: true,
            onUploadingChanged: (_) {},
            pickPhoto: (_) async => PickedProductPhoto(
              bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]),
              contentType: 'image/jpeg',
            ),
            uploadImage: (_, _) async =>
                throw const CampusApiException('Storage unavailable'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();

    expect(controller.text, 'https://example.test/products/existing.jpg');
    expect(find.text('Storage unavailable'), findsOneWidget);

    await tester.tap(find.text('Change photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();

    expect(controller.text, isEmpty);
    expect(find.text('Upload photo'), findsOneWidget);
  });
}
