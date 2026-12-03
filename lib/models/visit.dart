import 'dart:typed_data';

import 'geo_tag.dart';

/// The approval state of a field visit. An enum is a fixed list of choices,
/// so you can never accidentally write "aproved" with a typo.
enum VisitStatus {
  draft('Draft'),
  pending('Pending'),
  approved('Approved'),
  correction('Correction'),
  rejected('Rejected');

  const VisitStatus(this.label);

  /// Text shown on the status chip.
  final String label;

  /// Convert the backend's string ("pending", "approved", ...) to the enum.
  static VisitStatus fromApi(String value) =>
      VisitStatus.values.firstWhere((s) => s.name == value.toLowerCase());
}

/// One step in a visit's approval history ("Submitted for approval" ...).
class VisitEvent {
  const VisitEvent({
    required this.title,
    required this.by,
    required this.time,
    this.status,
    this.note,
  });

  final String title; // "Correction requested"
  final String by; // "Priya Sharma" or "You"
  final String time; // "Today 12:30 PM"
  final VisitStatus? status; // decides the dot color (null = grey)
  final String? note; // e.g. "GPS verified"

  factory VisitEvent.fromJson(Map<String, dynamic> json) => VisitEvent(
    title: json['title'] as String,
    by: json['by'] as String,
    time: json['time'] as String,
    status: json['status'] == null
        ? null
        : VisitStatus.fromApi(json['status'] as String),
    note: json['note'] as String?,
  );
}

/// One photo of a visit.
class VisitPhoto {
  const VisitPhoto(this.label, {this.bytes});

  final String label;
  final Uint8List? bytes; // the image itself. null = sample data
}

/// One field visit to a shop / distributor.
class Visit {
  const Visit({
    required this.id,
    required this.outletName,
    required this.area,
    required this.outletType,
    required this.status,
    required this.timeLabel,
    this.location = '',
    this.geo,
    this.purpose = 'Order booking',
    this.contactPerson = '',
    this.notes = '',
    this.teamLeadComment,
    this.photos = const [],
    this.orderValue,
    this.history = const [],
  });

  final String id; // e.g. "FV-2291"
  final String outletName; // e.g. "Sri Sai Traders"
  final String area; // e.g. "Kukatpally"
  final String outletType; // Retailer / Distributor
  final VisitStatus status;
  final String timeLabel; // e.g. "Today 11:05 AM"
  final String location; // e.g. "KPHB Colony, Kukatpally" (from GPS)
  final GeoTag? geo; // the exact GPS reading
  final String purpose; // Order booking / Follow-up / New outlet ...
  final String contactPerson;
  final String notes;
  final String? teamLeadComment; // the "?" means this can be null (no comment)
  final List<VisitPhoto> photos;
  final int? orderValue; // in rupees
  final List<VisitEvent> history; // newest first

  /// "Sri Sai Traders, Kukatpally". A draft may have no area yet.
  String get title => area.isEmpty ? outletName : '$outletName, $area';

  int get photoCount => photos.length;

  /// True when the Team Lead wants something fixed.
  bool get needsAttention => status == VisitStatus.correction;

  /// Only drafts and visits sent back for correction can be edited.
  /// Approved visits are read-only (as the design says).
  bool get isEditable =>
      status == VisitStatus.draft || status == VisitStatus.correction;

  /// Returns a copy with some fields changed. Objects here are immutable
  /// (all fields are final), so "editing" a visit = making a changed copy.
  Visit copyWith({
    String? outletName,
    String? area,
    String? location,
    GeoTag? geo,
    String? outletType,
    VisitStatus? status,
    String? timeLabel,
    String? purpose,
    String? contactPerson,
    String? notes,
    String? teamLeadComment,
    bool clearComment = false,
    List<VisitPhoto>? photos,
    int? orderValue,
    bool clearOrderValue = false,
    List<VisitEvent>? history,
  }) {
    return Visit(
      id: id,
      outletName: outletName ?? this.outletName,
      area: area ?? this.area,
      outletType: outletType ?? this.outletType,
      status: status ?? this.status,
      timeLabel: timeLabel ?? this.timeLabel,
      location: location ?? this.location,
      geo: geo ?? this.geo,
      purpose: purpose ?? this.purpose,
      contactPerson: contactPerson ?? this.contactPerson,
      notes: notes ?? this.notes,
      teamLeadComment: clearComment
          ? null
          : (teamLeadComment ?? this.teamLeadComment),
      photos: photos ?? this.photos,
      orderValue: clearOrderValue ? null : (orderValue ?? this.orderValue),
      history: history ?? this.history,
    );
  }

  factory Visit.fromJson(Map<String, dynamic> json) {
    return Visit(
      id: json['id'] as String,
      outletName: json['outlet_name'] as String,
      area: json['area'] as String,
      outletType: json['outlet_type'] as String,
      status: VisitStatus.fromApi(json['status'] as String),
      timeLabel: json['time_label'] as String,
      location: (json['location'] as String?) ?? '',
      purpose: (json['purpose'] as String?) ?? 'Order booking',
      contactPerson: (json['contact_person'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      teamLeadComment: json['team_lead_comment'] as String?,
      photos: [
        for (final label in (json['photos'] as List?) ?? const [])
          VisitPhoto(label as String),
      ],
      orderValue: json['order_value'] as int?,
      history: ((json['history'] as List?) ?? const [])
          .map((e) => VisitEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
