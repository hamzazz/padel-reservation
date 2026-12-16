import 'package:cloud_firestore/cloud_firestore.dart';

class AdminAlert {
  final String id;
  final String type;         // 'late_cancellations' | 'no_show'
  final String uid;
  final String name;
  final String phone;
  final int count;
  final String? reservationId;
  final String message;
  final DateTime createdAt;
  final bool resolved;

  AdminAlert({
    required this.id,
    required this.type,
    required this.uid,
    required this.name,
    required this.phone,
    required this.count,
    this.reservationId,
    required this.message,
    required this.createdAt,
    this.resolved = false,
  });

  factory AdminAlert.fromDoc(DocumentSnapshot doc) {
    final m = doc.data() as Map<String, dynamic>;
    DateTime created;
    final raw = m['createdAt'];
    if (raw is Timestamp) {
      created = raw.toDate();
    } else if (raw is String) {
      created = DateTime.parse(raw);
    } else {
      created = DateTime.now();
    }
    return AdminAlert(
      id: doc.id,
      type: m['type'] as String? ?? 'late_cancellations',
      uid: m['uid'] as String? ?? '',
      name: m['name'] as String? ?? '',
      phone: m['phone'] as String? ?? '',
      count: (m['count'] as int?) ?? 0,
      reservationId: m['reservationId'] as String?,
      message: m['message'] as String? ?? '',
      createdAt: created,
      resolved: m['resolved'] as bool? ?? false,
    );
  }
}
