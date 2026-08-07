class UserPoint {
  final int? id;
  final String name;
  final String category;
  final double latitude;
  final double longitude;

  UserPoint({
    this.id,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory UserPoint.fromMap(Map<String, dynamic> map) {
    return UserPoint(
      id: map['id'],
      name: map['name'],
      category: map['category'],
      latitude: map['latitude'],
      longitude: map['longitude'],
    );
  }
}