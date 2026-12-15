import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FieldPosition {
  const FieldPosition(this.latitude, this.longitude, this.accuracy, this.at);

  factory FieldPosition.fromDevice(Position position) => FieldPosition(
    position.latitude,
    position.longitude,
    position.accuracy,
    position.timestamp.toLocal(),
  );
  factory FieldPosition.fromJson(Map<String, dynamic> json) => FieldPosition(
    (json['latitude'] as num).toDouble(),
    (json['longitude'] as num).toDouble(),
    (json['accuracy'] as num).toDouble(),
    DateTime.parse(json['at'] as String).toLocal(),
  );

  final double latitude, longitude, accuracy;
  final DateTime at;

  String get coordinates =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
  String get description => '$coordinates (± ${accuracy.round()} m)';
  bool get isFresh =>
      DateTime.now().difference(at).abs() <= const Duration(minutes: 2);

  Map<String, Object> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'accuracy': accuracy,
    'at': at.toIso8601String(),
  };
}

class FieldLocation {
  const FieldLocation();

  Future<FieldPosition> current() async {
    if (!kIsWeb) {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const FieldWorkException(
          'Turn on Location Services and try again.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        throw const FieldWorkException(
          'Allow location access for FieldForce and try again.',
        );
      }
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 25),
      ),
    );
    return FieldPosition.fromDevice(position);
  }

  Stream<FieldPosition> watch() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    ),
  ).map(FieldPosition.fromDevice);
}

class FieldWorkException implements Exception {
  const FieldWorkException(this.message);
  final String message;
}

String locationError(Object error) => switch (error) {
  FieldWorkException(:final message) => message,
  PermissionDeniedException() =>
    'Allow location access for FieldForce and retry.',
  LocationServiceDisabledException() => 'Turn on Location Services and retry.',
  TimeoutException() =>
    'No location fix yet. Move somewhere with a clearer signal and retry.',
  _ => 'Location is unavailable. Check device location and browser permissions, then retry.',
};

class ShiftRecord {
  const ShiftRecord({
    required this.started,
    required this.checkIn,
    this.ended,
    this.checkOut,
  });

  factory ShiftRecord.fromJson(Map<String, dynamic> json) {
    final ended = json['ended'] as String?;
    final checkout = json['checkOut'] as Map<String, dynamic>?;
    return ShiftRecord(
      started: DateTime.parse(json['started'] as String).toLocal(),
      checkIn: FieldPosition.fromJson(json['checkIn'] as Map<String, dynamic>),
      ended: ended == null ? null : DateTime.parse(ended).toLocal(),
      checkOut: checkout == null ? null : FieldPosition.fromJson(checkout),
    );
  }

  final DateTime started;
  final DateTime? ended;
  final FieldPosition checkIn;
  final FieldPosition? checkOut;

  bool get isOpen => ended == null;
  Duration get duration => (ended ?? DateTime.now()).difference(started);

  Map<String, Object?> toJson() => {
    'started': started.toIso8601String(),
    'ended': ended?.toIso8601String(),
    'checkIn': checkIn.toJson(),
    'checkOut': checkOut?.toJson(),
  };
}

class LeadVisit {
  const LeadVisit({
    required this.outlet,
    required this.type,
    required this.details,
    required this.savedAt,
    required this.position,
    this.selfie,
  });

  factory LeadVisit.fromJson(Map<String, dynamic> json) => LeadVisit(
    outlet: json['outlet'] as String,
    type: json['type'] as String,
    details: json['details'] as String,
    savedAt: DateTime.parse(json['savedAt'] as String).toLocal(),
    position: FieldPosition.fromJson(json['position'] as Map<String, dynamic>),
  );

  final String outlet, type, details;
  final DateTime savedAt;
  final FieldPosition position;
  final Uint8List? selfie;

  Map<String, Object> toJson() => {
    'outlet': outlet,
    'type': type,
    'details': details,
    'savedAt': savedAt.toIso8601String(),
    'position': position.toJson(),
  };
}

class FieldWorkStorage {
  const FieldWorkStorage();
  static const _key = 'fieldforce.team_lead.TL-2041.field_work.v1';

  Future<String?> read() async => SharedPreferencesAsync().getString(_key);
  Future<void> write(String value) async =>
      SharedPreferencesAsync().setString(_key, value);
}

class FieldWorkData extends ChangeNotifier {
  FieldWorkData({
    this.location = const FieldLocation(),
    this.storage = const FieldWorkStorage(),
  }) {
    ready = _load();
  }

  final FieldLocation location;
  final FieldWorkStorage storage;
  final _shifts = <ShiftRecord>[];
  final _visits = <LeadVisit>[];
  late final Future<void> ready;

  bool loading = true;
  bool storageAvailable = true;
  bool _disposed = false;
  bool _foreground = false;
  int _watchRequest = 0;
  Future<void> _writes = Future.value();
  Future<void> _cancellation = Future.value();
  StreamSubscription<FieldPosition>? _watch;
  FieldPosition? livePosition;
  String? trackingError;

  List<ShiftRecord> get shifts => List.unmodifiable(_shifts.reversed);
  List<LeadVisit> get visits => List.unmodifiable(_visits.reversed);
  ShiftRecord? get active =>
      _shifts.lastOrNull?.isOpen == true ? _shifts.last : null;
  bool get tracking => _watch != null && trackingError == null;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _load() async {
    try {
      final stored = await storage.read();
      if (stored != null && !_disposed) {
        final json = jsonDecode(stored) as Map<String, dynamic>;
        final shifts = (json['shifts'] as List<dynamic>)
            .map((item) => ShiftRecord.fromJson(item as Map<String, dynamic>))
            .toList();
        final visits = (json['visits'] as List<dynamic>)
            .map((item) => LeadVisit.fromJson(item as Map<String, dynamic>))
            .toList();
        _shifts.addAll(shifts);
        _visits.addAll(visits);
      }
    } on Object {
      storageAvailable = false;
    } finally {
      loading = false;
      _changed();
      if (!_disposed && _foreground && active != null) {
        unawaited(_startTracking());
      }
    }
  }

  Future<void> _save() {
    final snapshot = jsonEncode({
      'shifts': _shifts.map((record) => record.toJson()).toList(),
      'visits': _visits.map((visit) => visit.toJson()).toList(),
    });
    _writes = _writes.then((_) async {
      try {
        await storage.write(snapshot);
        storageAvailable = true;
      } on Object {
        storageAvailable = false;
      }
      _changed();
    });
    return _writes;
  }

  void setForeground(bool foreground) {
    if (_disposed || _foreground == foreground) return;
    _foreground = foreground;
    if (foreground) {
      if (active != null) unawaited(_startTracking());
    } else {
      _stopTracking();
    }
    _changed();
  }

  void _stopTracking() {
    _watchRequest++;
    final watch = _watch;
    _watch = null;
    if (watch != null) {
      _cancellation = watch.cancel().catchError((Object _) {});
    }
    livePosition = null;
    trackingError = null;
  }

  Future<void> _startTracking() async {
    if (_disposed || !_foreground || active == null || _watch != null) return;
    final request = ++_watchRequest;
    trackingError = null;
    _changed();
    await _cancellation;
    if (_disposed || request != _watchRequest || !_foreground || active == null)
      return;
    try {
      _watch = location.watch().listen(
        (fix) {
          if (_disposed || request != _watchRequest) return;
          livePosition = fix;
          trackingError = null;
          _changed();
        },
        onError: (Object error) {
          if (_disposed || request != _watchRequest) return;
          trackingError = locationError(error);
          _changed();
        },
        onDone: () {
          if (_disposed || request != _watchRequest) return;
          _watch = null;
          trackingError ??=
              'Live location stopped. Retry tracking to reconnect.';
          _changed();
        },
      );
      _changed();
    } on Object catch (error) {
      if (request != _watchRequest) return;
      trackingError = locationError(error);
      _changed();
    }
  }

  void retryTracking() {
    _stopTracking();
    unawaited(_startTracking());
  }

  /// A completed evidence step requires a freshly captured selfie and location.
  Future<void> recordAttendance({
    required bool checkout,
    required bool demoMatch,
    required Uint8List selfie,
    required FieldPosition position,
  }) async {
    await ready;
    if (_disposed) return;
    _validateEvidence(selfie, position);
    if (!demoMatch) {
      throw const FieldWorkException(
        'Complete the demo face check before saving attendance.',
      );
    }
    final shift = active;
    final now = DateTime.now();
    if (checkout && shift != null) {
      _shifts[_shifts.length - 1] = ShiftRecord(
        started: shift.started,
        checkIn: shift.checkIn,
        ended: now,
        checkOut: position,
      );
      _stopTracking();
    } else if (!checkout && shift == null) {
      _shifts.add(ShiftRecord(started: now, checkIn: position));
      unawaited(_startTracking());
    } else {
      throw FieldWorkException(
        checkout
            ? 'You are already checked out.'
            : 'You are already checked in.',
      );
    }
    _changed();
    await _save();
  }

  Future<void> recordVisit({
    required String outlet,
    required String type,
    required String details,
    required Uint8List selfie,
    required FieldPosition position,
  }) async {
    await ready;
    if (_disposed) return;
    _validateEvidence(selfie, position);
    if (outlet.trim().isEmpty || details.trim().isEmpty) {
      throw const FieldWorkException(
        'Enter the customer or outlet and the visit details.',
      );
    }
    _visits.add(
      LeadVisit(
        outlet: outlet.trim(),
        type: type,
        details: details.trim(),
        savedAt: DateTime.now(),
        position: position,
        selfie: selfie,
      ),
    );
    _changed();
    await _save();
  }

  void _validateEvidence(Uint8List selfie, FieldPosition position) {
    if (selfie.isEmpty)
      throw const FieldWorkException('Capture a selfie to continue.');
    if (!position.isFresh) {
      throw const FieldWorkException('Refresh the location fix before saving.');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTracking();
    super.dispose();
  }
}
