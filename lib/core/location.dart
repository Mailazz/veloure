import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Phone ki location se area/city nikalna. Google API ki zaroorat nahi:
/// GPS (geolocator) + OpenStreetMap Nominatim (free, bina key).
class PlaceInfo {
  final double lat;
  final double lng;
  final String? area;
  final String? city;
  final String? street;
  PlaceInfo(this.lat, this.lng, {this.area, this.city, this.street});

  String get mapsLink => 'https://maps.google.com/?q=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
}

final mapsLinkRe = RegExp(r'https://maps\.google\.com/\?q=-?[0-9.]+,-?[0-9.]+');

Future<PlaceInfo> detectPlace() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw Exception('Please turn on Location (GPS) on your phone and try again.');
  }
  var perm = await Geolocator.checkPermission();
  if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
  if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
    throw Exception('Location permission is off. Allow it in phone settings, or type your area.');
  }
  final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high)
      .timeout(const Duration(seconds: 20));
  String? area, city, street;
  try {
    final r = await http
        .get(
          Uri.parse('https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=18&addressdetails=1'
              '&lat=${pos.latitude}&lon=${pos.longitude}'),
          headers: {'Accept-Language': 'en', 'User-Agent': 'Veloure/1.0 (student project)'},
        )
        .timeout(const Duration(seconds: 10));
    if (r.statusCode == 200) {
      final a = (jsonDecode(r.body)['address'] as Map?) ?? {};
      String? pick(List<String> keys) {
        for (final k in keys) {
          final v = a[k]?.toString().trim();
          if (v != null && v.isNotEmpty) return v;
        }
        return null;
      }

      area = pick(['suburb', 'neighbourhood', 'quarter', 'city_district', 'residential']);
      city = pick(['city', 'town', 'municipality', 'county', 'state_district']);
      final road = pick(['road', 'pedestrian', 'footway']);
      final no = pick(['house_number']);
      street = road == null ? null : (no == null ? road : '$no $road');
    }
  } catch (_) {
    // naam nahi mila to bhi GPS point mil gaya, user khud area likh sakta hai
  }
  return PlaceInfo(pos.latitude, pos.longitude, area: area, city: city, street: street);
}
