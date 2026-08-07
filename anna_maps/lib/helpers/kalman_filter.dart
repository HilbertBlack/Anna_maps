// lib/helpers/kalman_filter.dart

class Simple2DKalmanFilter {
  double _lat = 0.0;
  double _lng = 0.0;
  double _variance = -1.0; // Estimate error variance

  /// Higher value = higher resistance to sudden erratic GPS jumps
  final double processNoise;

  Simple2DKalmanFilter({this.processNoise = 3.0});

  void process({
    required double rawLat,
    required double rawLng,
    required double accuracy, // in meters from Geolocator
    required int timeStampMs,
  }) {
    if (_variance < 0) {
      // Initialize state with first GPS fix
      _lat = rawLat;
      _lng = rawLng;
      _variance = accuracy * accuracy;
      return;
    }

    // 1. Predict variance increase over time
    _variance += processNoise;

    // 2. Compute Kalman Gain (K)
    final double k = _variance / (_variance + accuracy * accuracy);

    // 3. Update estimated state
    _lat += k * (rawLat - _lat);
    _lng += k * (rawLng - _lng);

    // 4. Update estimation error covariance
    _variance = (1.0 - k) * _variance;
  }

  double get latitude => _lat;
  double get longitude => _lng;
}