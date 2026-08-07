import 'package:latlong2/latlong.dart';

class CampusPlace {
  final String id;
  final String name;
  final String category;
  final LatLng location;
  final bool isCustom;

  const CampusPlace({
    required this.id,
    required this.name,
    required this.category,
    required this.location,
    this.isCustom = false,
  });

  // Convert to JSON for local/remote database sync (Phase 2/3)
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'lat': location.latitude,
        'lng': location.longitude,
        'isCustom': isCustom,
      };

  // Construct from JSON
  factory CampusPlace.fromJson(Map<String, dynamic> json) => CampusPlace(
        id: json['id'],
        name: json['name'],
        category: json['category'],
        location: LatLng(
          (json['lat'] as num).toDouble(),
          (json['lng'] as num).toDouble(),
        ),
        isCustom: json['isCustom'] ?? false,
      );
}