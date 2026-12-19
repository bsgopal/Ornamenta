import '../../constants/api_constants.dart';

class DynamicCategory {
  final String id;
  final String name;
  final String slug;
  final String? iconEmoji;
  final int displayOrder;
  final String? imageUrl;

  const DynamicCategory({
    required this.id,
    required this.name,
    required this.slug,
    this.iconEmoji,
    this.displayOrder = 0,
    this.imageUrl,
  });

  factory DynamicCategory.fromJson(Map<String, dynamic> json) {
    final imageUrl = json['imageUrl']?.toString();
    return DynamicCategory(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      iconEmoji: json['iconEmoji']?.toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      imageUrl: imageUrl == null
          ? null
          : ApiConstants.resolveMediaUrl(imageUrl),
    );
  }
}
