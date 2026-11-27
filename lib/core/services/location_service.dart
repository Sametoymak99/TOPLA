import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../constants/location_constants.dart';

class LocationService {
  const LocationService();

  Future<LatLng> getCurrentOrFallbackPosition({String? preferredDistrict}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationConstants.coordinatesForDistrict(preferredDistrict);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return LocationConstants.coordinatesForDistrict(preferredDistrict);
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 4),
        ),
      );
      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      return LocationConstants.coordinatesForDistrict(preferredDistrict);
    }
  }
}
