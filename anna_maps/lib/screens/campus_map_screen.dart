import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_mbtiles/flutter_map_mbtiles.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';

import '../helpers/db_helper.dart';
import '../helpers/kalman_filter.dart';
import '../helpers/path_utils.dart';
import '../models/campus_place.dart';
import '../models/user_point.dart';
import '../services/building_service.dart';
import '../services/routing_service.dart';
import '../widgets/add_point_dialog.dart';
import '../widgets/distance_card.dart';
import '../widgets/saved_points_sheet.dart';
import '../widgets/speed_card.dart';


class CampusMapScreen extends StatefulWidget {
  const CampusMapScreen({super.key});

  @override
  State<CampusMapScreen> createState() => _CampusMapScreenState();
}

class _CampusMapScreenState extends State<CampusMapScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  final FocusNode _searchFocusNode = FocusNode();
  final RoutingService _routingService = RoutingService();
  final Simple2DKalmanFilter _kalmanFilter = Simple2DKalmanFilter(processNoise: 3.0);


  late AnimationController _markerAnimationController;
  Animation<LatLng>? _markerAnimation;

  MbTilesTileProvider? _tileProvider;
  LatLng _userPosition = const LatLng(13.0102, 80.2354);
  bool _isLoading = true;

  List<CampusPlace> _allPlaces = [];
  List<CampusPlace> _filteredPlaces = [];
  CampusPlace? _selectedPlace;

  // Local SQLite Saved Points
  List<UserPoint> _savedUserPoints = [];

  List<LatLng> _startLastMilePoints = [];
  List<LatLng> _mainRoadPoints = [];
  List<LatLng> _lastMilePoints = [];

  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

  double _userSpeedKmh = 0.0;
  double? _heading = 0.0;
  StreamSubscription<CompassEvent>? _compassSubscription;
  StreamSubscription<Position>? _positionSubscription;

  @override
  void initState() {
    super.initState();
    _markerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000), // 1-second gliding duration
    );
    _initMapAndLocation();
    _initCompass();
    _loadSavedUserPoints();
  }

  // Combine GeoJSON buildings and user-saved SQLite points for search
  List<CampusPlace> get _combinedSearchPlaces {
    final userPlaces = _savedUserPoints.map((pt) {
      return CampusPlace(
        id: 'saved_pin_${pt.id ?? pt.name}',
        name: pt.name,
        category: 'Saved Pin • ${pt.category}',
        location: LatLng(pt.latitude, pt.longitude),
      );
    }).toList();

    return [..._allPlaces, ...userPlaces];
  }

  // Load points saved in SQLite DB
  Future<void> _loadSavedUserPoints() async {
    final points = await DatabaseHelper.instance.getAllPoints();
    if (!mounted) return;
    setState(() {
      _savedUserPoints = points;
      if (_isSearching) {
        _filterSearch(_searchController.text);
      }
    });
  }

  void _animateMarkerTo(LatLng newPosition) {
    final oldPosition = _userPosition;

    _markerAnimation = LatLngTween(begin: oldPosition, end: newPosition).animate(
      CurvedAnimation(
        parent: _markerAnimationController,
        curve: Curves.fastOutSlowIn,
      ),
    )..addListener(() {
        setState(() {
          _userPosition = _markerAnimation!.value;
        });
      });

    _markerAnimationController.forward(from: 0.0);
  }

  void _initCompass() {
    _compassSubscription = FlutterCompass.events?.listen((CompassEvent event) {
      if (!mounted) return;
      if (event.heading != null) {
        setState(() {
          _heading = event.heading;
        });
      }
    });
  }

Future<void> _initMapAndLocation() async {
    final docDir = await getApplicationDocumentsDirectory();
    final file = File('${docDir.path}/anna_map_0_animate.mbtiles');

    if (!await file.exists()) {
      final byteData = await rootBundle.load('assets/anna_map_0_animate.mbtiles');
      await file.writeAsBytes(
        byteData.buffer.asUint8List(byteData.offsetInBytes, byteData.lengthInBytes),
      );
    }

    final provider = MbTilesTileProvider.fromPath(path: file.path);
    final buildings = await BuildingService.loadBuildingsFromAssets('assets/anna_map_0_buildings.geojson');
    await _routingService.loadRoadNetworkFromGeoJson('assets/anna_map_1_highways.geojson');

    await _determinePosition();

    if (!mounted) return;
    setState(() {
      _tileProvider = provider;
      _allPlaces = buildings;
      _filteredPlaces = _combinedSearchPlaces;
      _isLoading = false;
    });

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 2,
    );

    _positionSubscription = Geolocator.getPositionStream(locationSettings: locationSettings).listen((Position position) {
      if (!mounted) return;

      // 1. Pass raw GPS reading into Kalman Filter
      _kalmanFilter.process(
        rawLat: position.latitude,
        rawLng: position.longitude,
        accuracy: position.accuracy,
        timeStampMs: position.timestamp.millisecondsSinceEpoch,
      );

      // 2. Get smoothed coordinates
      final filteredPos = LatLng(_kalmanFilter.latitude, _kalmanFilter.longitude);

      // 3. Smoothly animate marker to the filtered coordinate
      _animateMarkerTo(filteredPos);

      setState(() {
        double speedKmh = position.speed * 3.6;
        _userSpeedKmh = speedKmh > 0.5 ? speedKmh : 0.0;

        if (_selectedPlace != null &&
            (_startLastMilePoints.isNotEmpty || _mainRoadPoints.isNotEmpty || _lastMilePoints.isNotEmpty)) {
          // 4. Recalculate route using filtered coordinate
          final result = _routingService.findShortestRoadPath(filteredPos, _selectedPlace!.location);
          _startLastMilePoints = result.startLastMilePath;
          _mainRoadPoints = result.mainRoadPath;
          _lastMilePoints = result.lastMilePath;
        }
      });
    });
  }
  
  Future<void> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Position position = await Geolocator.getCurrentPosition();
    setState(() {
      _userPosition = LatLng(position.latitude, position.longitude);
    });
  }

  double _calculateTotalRouteDistance() {
    final Distance distance = const Distance();
    double totalMeters = 0.0;

    for (int i = 0; i < _startLastMilePoints.length - 1; i++) {
      totalMeters += distance.as(
        LengthUnit.Meter,
        _startLastMilePoints[i],
        _startLastMilePoints[i + 1],
      );
    }

    for (int i = 0; i < _mainRoadPoints.length - 1; i++) {
      totalMeters += distance.as(
        LengthUnit.Meter,
        _mainRoadPoints[i],
        _mainRoadPoints[i + 1],
      );
    }

    for (int i = 0; i < _lastMilePoints.length - 1; i++) {
      totalMeters += distance.as(
        LengthUnit.Meter,
        _lastMilePoints[i],
        _lastMilePoints[i + 1],
      );
    }

    return totalMeters;
  }

  String _getFormattedDistance() {
    double meters = _calculateTotalRouteDistance();
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(2)} km';
    } else {
      return '${meters.round()} m';
    }
  }

  void _moveToLocation(CampusPlace place) {
    setState(() {
      _selectedPlace = place;
      _startLastMilePoints = [];
      _mainRoadPoints = [];
      _lastMilePoints = [];
      _isSearching = false;
      _searchController.text = place.name;
    });

    _searchFocusNode.unfocus();
    _mapController.move(place.location, 18.5);
  }

  void _calculateRoute() {
    if (_selectedPlace == null) return;

    final routeResult = _routingService.findShortestRoadPath(
      _userPosition,
      _selectedPlace!.location,
    );

    setState(() {
      _startLastMilePoints = routeResult.startLastMilePath;
      _mainRoadPoints = routeResult.mainRoadPath;
      _lastMilePoints = routeResult.lastMilePath;
    });

    final bounds = LatLngBounds.fromPoints([
      _userPosition,
      _selectedPlace!.location,
    ]);

    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(70.0),
        minZoom: 16.0,
        maxZoom: 19.0,
      ),
    );
  }

  void _clearSelection() {
    setState(() {
      _searchController.clear();
      _selectedPlace = null;
      _startLastMilePoints = [];
      _mainRoadPoints = [];
      _lastMilePoints = [];
      _filteredPlaces = _combinedSearchPlaces;
      _isSearching = false;
    });
    _searchFocusNode.unfocus();
  }

  void _filterSearch(String query) {
    setState(() {
      _isSearching = true;
      final pool = _combinedSearchPlaces;
      if (query.isEmpty) {
        _filteredPlaces = pool;
      } else {
        _filteredPlaces = pool
            .where((place) =>
                place.name.toLowerCase().contains(query.toLowerCase()) ||
                place.category.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
    });
  }

  @override
  void dispose() {
    _markerAnimationController.dispose();
    _compassSubscription?.cancel();
    _positionSubscription?.cancel();
    _tileProvider?.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  bool get _hasActiveRoute =>
      _selectedPlace != null &&
      (_startLastMilePoints.isNotEmpty ||
          _mainRoadPoints.isNotEmpty ||
          _lastMilePoints.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anna Univ Campus Navigation'),
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _userPosition,
              initialZoom: 17.0,
              minZoom: 15.0,
              maxZoom: 20.0,
              onTap: (_, _) {
                if (_isSearching) {
                  setState(() {
                    _isSearching = false;
                  });
                  _searchFocusNode.unfocus();
                }
              },
              onLongPress: (tapPosition, point) {
                showAddPointDialog(context, point.latitude, point.longitude, () {
                  _loadSavedUserPoints();
                });
              },
            ),
            children: [
              TileLayer(
                tileProvider: _tileProvider,
              ),
              if (_hasActiveRoute)
                PolylineLayer(
                  polylines: [
                    if (_startLastMilePoints.isNotEmpty)
                      Polyline(
                        points: _startLastMilePoints,
                        strokeWidth: 4.0,
                        color: const Color.fromARGB(255, 22, 192, 239),
                        pattern: StrokePattern.dashed(segments: [6, 6]),
                      ),
                    if (_mainRoadPoints.isNotEmpty)
                      Polyline(
                        points: _mainRoadPoints,
                        strokeWidth: 5.0,
                        color: Colors.blue,
                      ),
                    if (_lastMilePoints.isNotEmpty)
                      Polyline(
                        points: _lastMilePoints,
                        strokeWidth: 4.0,
                        color: const Color.fromARGB(255, 34, 178, 255),
                        pattern: StrokePattern.dashed(segments: [6, 6]),
                      ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _userPosition,
                    width: 40,
                    height: 40,
                    child: Transform.rotate(
                      angle: ((_heading ?? 0) * (3.1415926535897932 / 180)),
                      child: const Icon(
                        Icons.navigation,
                        color: Colors.blueAccent,
                        size: 38,
                      ),
                    ),
                  ),
                  if (_selectedPlace != null)
                    Marker(
                      point: _selectedPlace!.location,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: Tooltip(
                        message: _selectedPlace!.name,
                        child: const Icon(
                          Icons.location_on,
                          color: Colors.red,
                          size: 44,
                        ),
                      ),
                    ),
                  ..._savedUserPoints.map(
                    (point) => Marker(
                      point: LatLng(point.latitude, point.longitude),
                      width: 40,
                      height: 40,
                      alignment: Alignment.topCenter,
                      child: Tooltip(
                        message: "${point.name} (${point.category})",
                        child: const Icon(
                          Icons.push_pin,
                          color: Colors.deepOrange,
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Search Bar & Saved Points Bookmark Button
          Positioned(
            top: 15,
            left: 15,
            right: 15,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        elevation: 6,
                        borderRadius: BorderRadius.circular(12),
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          onTap: () {
                            setState(() {
                              _isSearching = true;
                              _filteredPlaces = _combinedSearchPlaces;
                            });
                          },
                          onChanged: _filterSearch,
                          decoration: InputDecoration(
                            hintText: 'Search buildings or saved pins...',
                            prefixIcon: const Icon(Icons.search, color: Colors.blueAccent),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: _clearSelection,
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.white,
                      child: IconButton(
                        icon: const Icon(Icons.bookmark_border, color: Colors.blueAccent),
                        tooltip: 'Saved Points',
                        onPressed: () {
                          showSavedPointsSheet(context, () {
                            _loadSavedUserPoints();
                          });
                        },
                      ),
                    ),
                  ],
                ),
                if (_isSearching)
                  Container(
                    margin: const EdgeInsets.only(top: 5),
                    constraints: const BoxConstraints(maxHeight: 280),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
                    ),
                    child: _filteredPlaces.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Text(
                              'No matching locations found',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            itemCount: _filteredPlaces.length,
                            separatorBuilder: (context, index) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final place = _filteredPlaces[index];
                              final isSavedPin = place.category.startsWith('Saved Pin');

                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  isSavedPin ? Icons.push_pin : Icons.place,
                                  color: isSavedPin ? Colors.deepOrange : Colors.redAccent,
                                ),
                                title: Text(
                                  place.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                subtitle: Text(
                                  place.category,
                                  style: TextStyle(
                                    color: isSavedPin ? Colors.deepOrange : Colors.grey[700],
                                    fontWeight: isSavedPin ? FontWeight.w500 : FontWeight.normal,
                                  ),
                                ),
                                onTap: () => _moveToLocation(place),
                              );
                            },
                          ),
                  ),
              ],
            ),
          ),

          // Speed & Distance Cards
          Positioned(
            bottom: 30,
            left: 15,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SpeedCard(speedKmh: _userSpeedKmh),
                if (_hasActiveRoute) ...[
                  const SizedBox(height: 8),
                  DistanceCard(formattedDistance: _getFormattedDistance()),
                ],
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (_selectedPlace != null) ...[
            FloatingActionButton.extended(
              heroTag: 'btnDirections',
              onPressed: _calculateRoute,
              backgroundColor: Colors.blueAccent,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.directions),
              label: const Text('Directions'),
            ),
            const SizedBox(height: 12),
          ],
          FloatingActionButton(
            heroTag: 'btnGPS',
            onPressed: () {
              _mapController.move(_userPosition, 17.5);
            },
            child: const Icon(Icons.gps_fixed),
          ),
        ],
      ),
    );
  }
}

class LatLngTween extends Tween<LatLng> {
  LatLngTween({required LatLng begin, required LatLng end})
      : super(begin: begin, end: end);

  @override
  LatLng transform(double t) {
    final lat = begin!.latitude + (end!.latitude - begin!.latitude) * t;
    final lng = begin!.longitude + (end!.longitude - begin!.longitude) * t;
    return LatLng(lat, lng);
  }
}