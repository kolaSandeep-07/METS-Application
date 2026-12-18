
import 'dart:typed_data';

import 'geo_tag.dart';

enum VisitStatus {
  draft('Draft'),
  pending('Pending'),
  approved('Approved'),
  correction('Correction'),
  rejected('Rejected');

  const VisitStatus(this.label);

  final String label;

  static VisitStatus fromApi(String value) {
    switch (value.toLowerCase()) {
      case 'draft':
        return VisitStatus.draft;
      case 'submitted':
      case 'pending':
        return VisitStatus.pending;
      case 'approved':
        return VisitStatus.approved;
      case 'correction_requested':
      case 'correction':
        return VisitStatus.correction;
      case 'rejected':
        return VisitStatus.rejected;
      default:
        throw FormatException('Unknown visit status: $value');
    }
  }
}

class VisitEvent {
  const VisitEvent({
    required this.title,
    required this.by,
    required this.time,
    this.status,
    this.note,
  });

  final String title;
  final String by;
  final String time;
  final VisitStatus? status;
  final String? note;

  factory VisitEvent.fromJson(Map<String, dynamic> json) {
    return VisitEvent(
      title: json['title']?.toString() ?? '',
      by: json['by']?.toString() ?? '',
      time: json['time']?.toString() ?? '',
      status: json['status'] == null
          ? null
          : VisitStatus.fromApi(json['status'].toString()),
      note: json['note']?.toString(),
    );
  }
}

class VisitPhoto {
  const VisitPhoto(this.label, {this.bytes});

  final String label;
  final Uint8List? bytes;
}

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
    this.customerId,
    this.retailerId,
    this.visitDate,
    this.history = const [],
  });

  final String id;
  final String outletName;
  final String area;
  final String outletType;
  final VisitStatus status;
  final String timeLabel;
  final String location;
  final GeoTag? geo;
  final String purpose;
  final String contactPerson;
  final String notes;
  final String? teamLeadComment;
  final List<VisitPhoto> photos;
  final int? orderValue;
  final int? customerId;
  final int? retailerId;
  final DateTime? visitDate;
  final List<VisitEvent> history;

  String get title => area.isEmpty ? outletName : '$outletName, $area';

  int get photoCount => photos.length;

  bool get needsAttention => status == VisitStatus.correction;

  bool get isEditable =>
      status == VisitStatus.draft ||
      status == VisitStatus.correction ||
      status == VisitStatus.rejected;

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
    int? customerId,
    int? retailerId,
    DateTime? visitDate,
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
      customerId: customerId ?? this.customerId,
      retailerId: retailerId ?? this.retailerId,
      visitDate: visitDate ?? this.visitDate,
      history: history ?? this.history,
    );
  }

  /// Converts the existing local/demo JSON format.
  factory Visit.fromJson(Map<String, dynamic> json) {
    return Visit(
      id: json['id'].toString(),
      outletName: json['outlet_name']?.toString() ?? '',
      area: json['area']?.toString() ?? '',
      outletType: json['outlet_type']?.toString() ?? '',
      status: VisitStatus.fromApi(json['status']?.toString() ?? 'draft'),
      timeLabel: json['time_label']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      purpose: json['purpose']?.toString() ?? 'Order booking',
      contactPerson: json['contact_person']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
      teamLeadComment: json['team_lead_comment']?.toString(),
      photos: [
        for (final item in (json['photos'] as List?) ?? const [])
          VisitPhoto(item.toString()),
      ],
      orderValue: int.tryParse(json['order_value']?.toString() ?? ''),
      customerId: int.tryParse(json['customer_id']?.toString() ?? ''),
      retailerId: int.tryParse(json['retailer_id']?.toString() ?? ''),
      visitDate: DateTime.tryParse(json['visit_date']?.toString() ?? ''),
      history: ((json['history'] as List?) ?? const [])
          .whereType<Map>()
          .map(
            (item) => VisitEvent.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList(),
    );
  }

  /// Converts the actual FastAPI VisitResponse.
  factory Visit.fromBackendJson(
    Map<String, dynamic> json, {
    String? customerName,
    String? retailerName,
  }) {
    final customerId = json['customer_id'];
    final retailerId = json['retailer_id'];

    final visitDate = DateTime.tryParse(
      json['visit_date']?.toString() ?? '',
    );

    final dateLabel = visitDate == null
        ? 'Date unavailable'
        : '${visitDate.day.toString().padLeft(2, '0')}/'
          '${visitDate.month.toString().padLeft(2, '0')}/'
          '${visitDate.year}';

    final resolvedCustomer = customerName ?? json['customer_name']?.toString();
    final resolvedRetailer = retailerName ?? json['retailer_name']?.toString();
    final partyName = customerId != null
        ? (resolvedCustomer?.isNotEmpty == true ? resolvedCustomer! : 'Customer #$customerId')
        : retailerId != null
            ? (resolvedRetailer?.isNotEmpty == true ? resolvedRetailer! : 'Retailer #$retailerId')
            : 'Unassigned visit';

    return Visit(
      id: json['id'].toString(),
      outletName: partyName,
      area: '',
      outletType: customerId != null ? 'Customer' : 'Retailer',
      status: VisitStatus.fromApi(
        json['status']?.toString() ?? 'draft',
      ),
      timeLabel: dateLabel,
      purpose: json['purpose']?.toString() ?? '',
      customerId: int.tryParse(customerId?.toString() ?? ''),
      retailerId: int.tryParse(retailerId?.toString() ?? ''),
      visitDate: visitDate,
      notes: json['notes']?.toString() ?? '',
      teamLeadComment: json['rejection_reason']?.toString(),
    );
  }
}
