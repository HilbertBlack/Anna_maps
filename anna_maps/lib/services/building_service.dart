import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import '../models/campus_place.dart';

class BuildingService {
  /// Maps raw building name strings to clean, standardized categories
  static String _deriveCategory(String name, Map<String, dynamic> properties) {
    final lowerName = name.toLowerCase();

    if (lowerName.contains('department') || lowerName.contains('dept')) {
      return 'Department';
    }
    if (lowerName.contains('library')) {
      return 'Library';
    }
    if (lowerName.contains('hostel') || lowerName.contains('hall of residence')) {
      return 'Hostel';
    }
    if (lowerName.contains('canteen') || lowerName.contains('mess') || lowerName.contains('food')) {
      return 'Food & Dining';
    }
    if (lowerName.contains('auditorium') || lowerName.contains('hall')) {
      return 'Auditorium';
    }
    if (lowerName.contains('office') || lowerName.contains('admin')) {
      return 'Administration';
    }
    if (lowerName.contains('lab')) {
      return 'Laboratory';
    }
    if (lowerName.contains('bank') || lowerName.contains('atm')) {
      return 'Bank / ATM';
    }
    if (lowerName.contains('center') || lowerName.contains('centre')) {
      return 'Center';
    }
    if (lowerName.contains('sports') || lowerName.contains('ground') || lowerName.contains('stadium')) {
      return 'Sports';
    }

    // Fallback to explicit amenity or generic label
    return properties['amenity']?.toString() ?? 'Campus Building';
  }

  static Future<List<CampusPlace>> loadBuildingsFromAssets(String jsonAssetPath) async {
    try {
      final jsonString = await rootBundle.loadString(jsonAssetPath);
      final decodedData = json.decode(jsonString);

      List<CampusPlace> places = [];

      if (decodedData is Map<String, dynamic> && decodedData.containsKey('features')) {
        final features = decodedData['features'] as List;

        for (var i = 0; i < features.length; i++) {
          final feature = features[i];
          final properties = feature['properties'] as Map<String, dynamic>? ?? {};
          final geometry = feature['geometry'] as Map<String, dynamic>?;

          if (geometry == null) continue;

          String? name = properties['name'] ??
              properties['official_name'] ??
              properties['name:en'] ??
              properties['description'];

          if (name == null) continue;

          String cleanName = name.toString().trim();

          // Filter out generic placeholders like "yes"
          final invalidNames = {'yes', 'no', 'true', 'false', 'building', 'unnamed', 'null'};
          if (cleanName.isEmpty || invalidNames.contains(cleanName.toLowerCase())) {
            continue;
          }

          // Filter out pure numbers
          if (double.tryParse(cleanName) != null || int.tryParse(cleanName) != null) {
            continue;
          }

          // Use string-matching rule to assign clean category
          String category = _deriveCategory(cleanName, properties);

          final type = geometry['type'];
          LatLng? location;

          if (type == 'Point') {
            final coords = geometry['coordinates'] as List;
            location = LatLng(
              (coords[1] as num).toDouble(),
              (coords[0] as num).toDouble(),
            );
          } else if (type == 'Polygon') {
            final ring = (geometry['coordinates'] as List)[0] as List;
            double sumLat = 0, sumLng = 0;
            for (var pt in ring) {
              sumLng += (pt[0] as num).toDouble();
              sumLat += (pt[1] as num).toDouble();
            }
            location = LatLng(sumLat / ring.length, sumLng / ring.length);
          } else if (type == 'MultiPolygon') {
            final polygon = (geometry['coordinates'] as List)[0] as List;
            final ring = polygon[0] as List;
            double sumLat = 0, sumLng = 0;
            for (var pt in ring) {
              sumLng += (pt[0] as num).toDouble();
              sumLat += (pt[1] as num).toDouble();
            }
            location = LatLng(sumLat / ring.length, sumLng / ring.length);
          }

          if (location != null) {
            places.add(CampusPlace(
              id: properties['id']?.toString() ?? 'bldg_$i',
              name: cleanName,
              category: category,
              location: location,
            ));
          }
        }
      }

      print("SUCCESS: Loaded ${places.length} clean campus building targets.");
      return places;

    } catch (e, stack) {
      print("ERROR: Failed to parse $jsonAssetPath -> $e");
      print(stack);
      return [];
    }
  }
}