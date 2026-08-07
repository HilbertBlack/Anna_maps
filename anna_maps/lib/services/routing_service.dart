import 'dart:collection';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class RoadNode {
  final String id;
  final LatLng location;

  RoadNode(this.id, this.location);
}

class RoadEdge {
  final String targetNodeId;
  final double distanceInMeters;

  RoadEdge(this.targetNodeId, this.distanceInMeters);
}

/// Helper class to return both the road path and the off-road access connector
// 1. Update the RouteResult model class
class RouteResult {
  final List<LatLng> startLastMilePath; // Dotted line: User -> Road entry
  final List<LatLng> mainRoadPath;      // Solid line: Main road path
  final List<LatLng> lastMilePath;       // Dotted line: Road exit -> Building

  RouteResult({
    required this.startLastMilePath,
    required this.mainRoadPath,
    required this.lastMilePath,
  });
}
class ProjectionResult {
  final LatLng projectedPoint;
  final String nodeAId;
  final String nodeBId;
  final double distanceToSegment;

  ProjectionResult({
    required this.projectedPoint,
    required this.nodeAId,
    required this.nodeBId,
    required this.distanceToSegment,
  });
}


class RoutingService {
  final Map<String, RoadNode> _roadNodes = {};
  final Map<String, List<RoadEdge>> _roadAdjacency = {};
  bool _isGraphLoaded = false;

  bool get isGraphLoaded => _isGraphLoaded;
  int get nodeCount => _roadNodes.length;

  String _makeNodeKey(double lat, double lng) {
    return "${lat.toStringAsFixed(5)},${lng.toStringAsFixed(5)}";
  }

  Future<void> loadRoadNetworkFromGeoJson(String geoJsonAssetPath) async {
    try {
      final jsonString = await rootBundle.loadString(geoJsonAssetPath);
      final data = json.decode(jsonString);

      _roadNodes.clear();
      _roadAdjacency.clear();

      final features = data['features'] as List? ?? [];

      for (var feature in features) {
        final geometry = feature['geometry'];
        if (geometry == null) continue;

        final type = geometry['type'];
        List<List<dynamic>> lineSegments = [];

        if (type == 'LineString') {
          lineSegments.add((geometry['coordinates'] as List).cast<dynamic>());
        } else if (type == 'MultiLineString') {
          for (var seg in (geometry['coordinates'] as List)) {
            lineSegments.add((seg as List).cast<dynamic>());
          }
        }

        for (var coordinates in lineSegments) {
          for (int i = 0; i < coordinates.length - 1; i++) {
            final p1Coords = coordinates[i];
            final p2Coords = coordinates[i + 1];

            final double lng1 = (p1Coords[0] as num).toDouble();
            final double lat1 = (p1Coords[1] as num).toDouble();
            final double lng2 = (p2Coords[0] as num).toDouble();
            final double lat2 = (p2Coords[1] as num).toDouble();

            final p1 = LatLng(lat1, lng1);
            final p2 = LatLng(lat2, lng2);

            final id1 = _makeNodeKey(lat1, lng1);
            final id2 = _makeNodeKey(lat2, lng2);

            _roadNodes.putIfAbsent(id1, () => RoadNode(id1, p1));
            _roadNodes.putIfAbsent(id2, () => RoadNode(id2, p2));

            final dist = Geolocator.distanceBetween(lat1, lng1, lat2, lng2);

            _roadAdjacency.putIfAbsent(id1, () => []).add(RoadEdge(id2, dist));
            _roadAdjacency.putIfAbsent(id2, () => []).add(RoadEdge(id1, dist));
          }
        }
      }

      _isGraphLoaded = _roadNodes.isNotEmpty;
      print("SUCCESS: Loaded $_isGraphLoaded road graph with ${_roadNodes.length} intersections.");
    } catch (e) {
      print("ERROR: Failed loading GeoJSON road graph: $e");
    }
  }

  /// Finds the closest point on any road segment (perpendicular projection)
  ProjectionResult? _findClosestPointOnRoadNetwork(LatLng point) {
    if (_roadNodes.isEmpty) return null;

    ProjectionResult? bestProjection;
    double minDistance = double.infinity;

    _roadAdjacency.forEach((nodeAId, edges) {
      final nodeA = _roadNodes[nodeAId]!;
      for (var edge in edges) {
        final nodeB = _roadNodes[edge.targetNodeId]!;

        final projPoint = _projectPointOntoSegment(point, nodeA.location, nodeB.location);
        final dist = Geolocator.distanceBetween(
          point.latitude, point.longitude,
          projPoint.latitude, projPoint.longitude,
        );

        if (dist < minDistance) {
          minDistance = dist;
          bestProjection = ProjectionResult(
            projectedPoint: projPoint,
            nodeAId: nodeAId,
            nodeBId: edge.targetNodeId,
            distanceToSegment: dist,
          );
        }
      }
    });

    return bestProjection;
  }

  /// Vector mathematical projection onto line segment [A, B]
  LatLng _projectPointOntoSegment(LatLng p, LatLng a, LatLng b) {
    final double x = p.longitude;
    final double y = p.latitude;
    final double x1 = a.longitude;
    final double y1 = a.latitude;
    final double x2 = b.longitude;
    final double y2 = b.latitude;

    final double dx = x2 - x1;
    final double dy = y2 - y1;

    if (dx == 0 && dy == 0) return a;

    // t represents position along vector AB (0.0 = A, 1.0 = B)
    double t = ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy);
    t = t.clamp(0.0, 1.0);

    return LatLng(y1 + t * dy, x1 + t * dx);
  }

String _getBestEntryNode(ProjectionResult startProj, ProjectionResult endProj) {
  double distA = _calculateDistanceInMeters(startProj.projectedPoint, _roadNodes[startProj.nodeAId]!.location) +
      _calculateDistanceInMeters(_roadNodes[startProj.nodeAId]!.location, endProj.projectedPoint);

  double distB = _calculateDistanceInMeters(startProj.projectedPoint, _roadNodes[startProj.nodeBId]!.location) +
      _calculateDistanceInMeters(_roadNodes[startProj.nodeBId]!.location, endProj.projectedPoint);

  return distA < distB ? startProj.nodeAId : startProj.nodeBId;
}

String _getBestExitNode(ProjectionResult startProj, ProjectionResult endProj) {
  double distA = _calculateDistanceInMeters(endProj.projectedPoint, _roadNodes[endProj.nodeAId]!.location) +
      _calculateDistanceInMeters(_roadNodes[endProj.nodeAId]!.location, startProj.projectedPoint);

  double distB = _calculateDistanceInMeters(endProj.projectedPoint, _roadNodes[endProj.nodeBId]!.location) +
      _calculateDistanceInMeters(_roadNodes[endProj.nodeBId]!.location, startProj.projectedPoint);

  return distA < distB ? endProj.nodeAId : endProj.nodeBId;
}
  double _calculateDistanceInMeters(LatLng p1, LatLng p2) {
    const Distance distance = Distance();
    return distance.as(LengthUnit.Meter, p1, p2);
  }

  /// Calculates shortest road path and returns separate main road & last-mile dotted paths
RouteResult findShortestRoadPath(LatLng startPoint, LatLng endPoint) {
    if (!_isGraphLoaded || _roadNodes.isEmpty) {
      return RouteResult(
        startLastMilePath: [],
        mainRoadPath: [startPoint, endPoint],
        lastMilePath: [],
      );
    }

    final startProj = _findClosestPointOnRoadNetwork(startPoint);
    final endProj = _findClosestPointOnRoadNetwork(endPoint);

    if (startProj == null || endProj == null) {
      return RouteResult(
        startLastMilePath: [],
        mainRoadPath: [startPoint, endPoint],
        lastMilePath: [],
      );
    }

    // CASE 1: Both source and destination snap to the EXACT SAME road segment
    if (startProj.nodeAId == endProj.nodeAId && startProj.nodeBId == endProj.nodeBId) {
      List<LatLng> trimmedSameEdgePath = [
        startProj.projectedPoint,
        endProj.projectedPoint,
      ];

      return RouteResult(
        startLastMilePath: [startPoint, startProj.projectedPoint],
        mainRoadPath: trimmedSameEdgePath,
        lastMilePath: [endProj.projectedPoint, endPoint],
      );
    }

    // CASE 2: Routing across different road segments
    // Pick the node on the start edge that moves TOWARD the destination node
    final startNodeId = _getBestEntryNode(startProj, endProj);
    final endNodeId = _getBestExitNode(startProj, endProj);

    // Dijkstra Algorithm
    final distances = <String, double>{};
    final previous = <String, String?>{};
    final SplayTreeSet<String> queue = SplayTreeSet((a, b) {
      int cmp = (distances[a] ?? double.infinity).compareTo(distances[b] ?? double.infinity);
      return cmp == 0 ? a.compareTo(b) : cmp;
    });

    for (var nodeId in _roadNodes.keys) {
      distances[nodeId] = double.infinity;
      previous[nodeId] = null;
    }

    distances[startNodeId] = 0;
    queue.add(startNodeId);

    while (queue.isNotEmpty) {
      final current = queue.first;
      queue.remove(current);

      if (current == endNodeId) break;

      final neighbors = _roadAdjacency[current] ?? [];
      for (var edge in neighbors) {
        final alt = distances[current]! + edge.distanceInMeters;
        if (alt < (distances[edge.targetNodeId] ?? double.infinity)) {
          queue.remove(edge.targetNodeId);
          distances[edge.targetNodeId] = alt;
          previous[edge.targetNodeId] = current;
          queue.add(edge.targetNodeId);
        }
      }
    }

    final List<String> nodePath = [];
    String? curr = endNodeId;
    while (curr != null) {
      nodePath.insert(0, curr);
      curr = previous[curr];
    }

    if (nodePath.isEmpty || nodePath.first != startNodeId) {
      return RouteResult(
        startLastMilePath: [],
        mainRoadPath: [startPoint, endPoint],
        lastMilePath: [],
      );
    }

    // Assemble trimmed main road polyline:
    // Starts at startProj.projectedPoint -> intermediate road nodes -> ends at endProj.projectedPoint
    List<LatLng> trimmedMainRoad = [startProj.projectedPoint];

    for (var id in nodePath) {
      // Avoid inserting duplicate points if projection is already at the node location
      LatLng nodeLoc = _roadNodes[id]!.location;
      if (trimmedMainRoad.last != nodeLoc) {
        trimmedMainRoad.add(nodeLoc);
      }
    }

    if (trimmedMainRoad.last != endProj.projectedPoint) {
      trimmedMainRoad.add(endProj.projectedPoint);
    }

    return RouteResult(
      startLastMilePath: [startPoint, startProj.projectedPoint],
      mainRoadPath: trimmedMainRoad,
      lastMilePath: [endProj.projectedPoint, endPoint],
    );
  }

  String _getCloserNode(LatLng point, String idA, String idB) {
    final posA = _roadNodes[idA]!.location;
    final posB = _roadNodes[idB]!.location;

    final distA = Geolocator.distanceBetween(point.latitude, point.longitude, posA.latitude, posA.longitude);
    final distB = Geolocator.distanceBetween(point.latitude, point.longitude, posB.latitude, posB.longitude);

    return distA < distB ? idA : idB;
  }
}


// Add this data model class at the bottom of routing_service.dart
class RoadProjection {
  final LatLng projectedPoint;
  final String nodeAId;
  final String nodeBId;
  final double distanceInMeters;

  RoadProjection({
    required this.projectedPoint,
    required this.nodeAId,
    required this.nodeBId,
    required this.distanceInMeters,
  });
}