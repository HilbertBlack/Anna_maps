// lib/helpers/path_utils.dart
import 'package:latlong2/latlong.dart';

class PathUtils {
  /// Projects [user] position perpendicularly onto the road segment ([p1], [p2])
  static LatLng projectPointToSegment(LatLng user, LatLng p1, LatLng p2) {
    final double x = user.longitude;
    final double y = user.latitude;
    final double x1 = p1.longitude;
    final double y1 = p1.latitude;
    final double x2 = p2.longitude;
    final double y2 = p2.latitude;

    final double dx = x2 - x1;
    final double dy = y2 - y1;

    if (dx == 0 && dy == 0) return p1;

    // Vector projection factor t clamped to segment bounds [0.0, 1.0]
    double t = ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy);
    t = t.clamp(0.0, 1.0);

    return LatLng(y1 + t * dy, x1 + t * dx);
  }

  /// Trims nodes that are behind the user and sets the route start to the projected point on the road
  static List<LatLng> trimBacktrackNodes(LatLng userPos, List<LatLng> mainPath) {
    if (mainPath.length < 2) return mainPath;

    int closestSegmentIndex = 0;
    double minDistance = double.infinity;
    const Distance distanceCalc = Distance();

    // Find the active segment on the road network closest to the user
    for (int i = 0; i < mainPath.length - 1; i++) {
      final LatLng projected = projectPointToSegment(userPos, mainPath[i], mainPath[i + 1]);
      final double dist = distanceCalc.as(LengthUnit.Meter, userPos, projected);

      if (dist < minDistance) {
        minDistance = dist;
        closestSegmentIndex = i;
      }
    }

    // Retain only nodes ahead of the current segment
    final List<LatLng> trimmedPath = mainPath.sublist(closestSegmentIndex + 1);

    // Calculate user's on-road projection point and place it as the first point
    final LatLng projectedStart = projectPointToSegment(
      userPos,
      mainPath[closestSegmentIndex],
      mainPath[closestSegmentIndex + 1],
    );
    trimmedPath.insert(0, projectedStart);

    return trimmedPath;
  }
}