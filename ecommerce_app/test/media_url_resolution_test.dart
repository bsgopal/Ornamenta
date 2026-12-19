import 'package:ecommerce_app/constants/api_constants.dart';
import 'package:ecommerce_app/core/models/cms.dart';
import 'package:ecommerce_app/core/product.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('relative backend media paths use the configured API origin', () {
    final base = Uri.parse(ApiConstants.baseUrl);

    expect(
      ApiConstants.resolveMediaUrl('/api/images/asset-id'),
      base.replace(path: '/api/images/asset-id').toString(),
    );
    expect(
      ApiConstants.resolveMediaUrl('/media/catalogue/photo.jpg'),
      base.replace(path: '/media/catalogue/photo.jpg').toString(),
    );
  });

  test(
    'stored loopback media URLs are rewritten for the current client host',
    () {
      final base = Uri.parse(ApiConstants.baseUrl);
      final resolved = Uri.parse(
        ApiConstants.resolveMediaUrl(
          'http://127.0.0.1:5080/api/images/asset-id?variant=thumbnail',
        ),
      );

      expect(resolved.host, base.host);
      expect(resolved.port, base.port);
      expect(resolved.path, '/api/images/asset-id');
      expect(resolved.queryParameters['variant'], 'thumbnail');
    },
  );

  test(
    'CMS image fields resolve backend paths but preserve external images',
    () {
      final expectedUrl = ApiConstants.resolveMediaUrl('/api/images/asset-id');

      expect(
        Product.fromJson({
          'id': 'product',
          'name': 'Product',
          'images': ['http://localhost:5080/api/images/asset-id'],
        }).images,
        [expectedUrl],
      );
      expect(
        HeroSlide.fromJson({
          'title': '',
          'subtitle': '',
          'cta': '',
          'location': '',
          'imageUrl': '/api/images/asset-id',
        }).imageUrl,
        expectedUrl,
      );
      expect(
        HomeSectionContent.fromJson({
          'sectionId': 'hero',
          'imageUrl': '/api/images/asset-id',
        }).imageUrl,
        expectedUrl,
      );
      expect(
        ShopCollection.fromJson({
          'id': 'featured',
          'name': 'Featured',
          'route': '/collection/featured',
          'imageUrl': '/api/images/asset-id',
        }).imageUrl,
        expectedUrl,
      );
      expect(
        ShopCollection.fromJson({
          'id': 'external',
          'name': 'External',
          'route': '/collection/external',
          'imageUrl': 'https://cdn.example.com/featured.jpg',
        }).imageUrl,
        'https://cdn.example.com/featured.jpg',
      );
    },
  );

  test('desktop platforms default to localhost API origin', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      expect(ApiConstants.baseUrl, 'http://127.0.0.1:5080');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
