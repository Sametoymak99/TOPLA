import 'package:latlong2/latlong.dart';

class LocationConstants {
  LocationConstants._();

  static const LatLng defaultIstanbulCenter = LatLng(40.9903, 29.0292); // Kadıköy

  static const Map<String, List<String>> citiesAndDistricts = {
    'İstanbul': [
      'Kadıköy',
      'Beşiktaş',
      'Şişli',
      'Üsküdar',
      'Ataşehir',
      'Maltepe',
      'Bakırköy',
      'Sarıyer',
    ],
    'Ankara': [
      'Çankaya',
      'Yenimahalle',
      'Keçiören',
      'Etimesgut',
      'Gölbaşı',
    ],
    'İzmir': [
      'Konak',
      'Karşıyaka',
      'Bornova',
      'Buca',
      'Urla',
    ],
  };

  static const Map<String, LatLng> districtCoordinates = {
    'Kadıköy': LatLng(40.9819, 29.0272),
    'Beşiktaş': LatLng(41.0430, 29.0073),
    'Şişli': LatLng(41.0605, 28.9872),
    'Üsküdar': LatLng(41.0238, 29.0152),
    'Ataşehir': LatLng(40.9923, 29.1244),
    'Maltepe': LatLng(40.9351, 29.1306),
    'Bakırköy': LatLng(40.9801, 28.8720),
    'Sarıyer': LatLng(41.1668, 29.0572),
    'Çankaya': LatLng(39.9030, 32.8597),
    'Yenimahalle': LatLng(39.9717, 32.8115),
    'Konak': LatLng(38.4189, 27.1287),
    'Karşıyaka': LatLng(38.4598, 27.1157),
    'Bornova': LatLng(38.4622, 27.2163),
  };

  static LatLng coordinatesForDistrict(String? district) {
    if (district == null) return defaultIstanbulCenter;
    return districtCoordinates[district] ?? defaultIstanbulCenter;
  }
}
