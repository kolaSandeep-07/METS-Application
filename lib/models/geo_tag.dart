/// A GPS reading: where the phone was, and when.
class GeoTag {
  const GeoTag({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.time,
    required this.place,
    required this.address,
  });

  final double latitude;
  final double longitude;
  final int accuracy; // in meters: the real position is within this distance
  final DateTime time;
  final String place; // short name, e.g. "KPHB Colony"
  final String address; // full address

  String get coordinates => formatCoordinates(latitude, longitude);

  /// 17.4933, 78.3996 -> "17.4933° N, 78.3996° E"
  static String formatCoordinates(double lat, double lng) =>
      '${lat.abs().toStringAsFixed(4)}° ${lat < 0 ? 'S' : 'N'}, '
      '${lng.abs().toStringAsFixed(4)}° ${lng < 0 ? 'W' : 'E'}';
}
