import 'package:latlong2/latlong.dart';

enum SafeZoneType {
  police,
  hospital,
  clinic,
  pharmacy,
}

class SafeZone {
  final String id;
  final String name;
  final SafeZoneType type;
  final LatLng location;
  final String? address;
  final String? phone;
  final String? openingHours;
  final double? rating;

  SafeZone({
    required this.id,
    required this.name,
    required this.type,
    required this.location,
    this.address,
    this.phone,
    this.openingHours,
    this.rating,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.toString(),
    'latitude': location.latitude,
    'longitude': location.longitude,
    'address': address,
    'phone': phone,
    'openingHours': openingHours,
    'rating': rating,
  };

  factory SafeZone.fromJson(Map<String, dynamic> json) => SafeZone(
    id: json['id'],
    name: json['name'],
    type: SafeZoneType.values.firstWhere(
      (e) => e.toString() == json['type'],
      orElse: () => SafeZoneType.police,
    ),
    location: LatLng(
      json['latitude'],
      json['longitude'],
    ),
    address: json['address'],
    phone: json['phone'],
    openingHours: json['openingHours'],
    rating: json['rating'],
  );
}