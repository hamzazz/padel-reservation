import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/admin_alert.dart';
import '../models/reservation.dart';
import '../services/reservation_service.dart';

class AdminService {
  final _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _alerts =>
      _db.collection('admin_alerts');

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _reservations =>
      _db.collection('reservations');

  // ── Alerts ────────────────────────────────────────────────────────────

  Future<List<AdminAlert>> getUnresolvedAlerts() async {
    try {
      final snap = await _alerts
          .where('resolved', isEqualTo: false)
          .orderBy('createdAt', descending: true)
          .get();
      return snap.docs.map(AdminAlert.fromDoc).toList();
    } catch (_) {
      // If index not ready, fall back without ordering
      try {
        final snap = await _alerts.where('resolved', isEqualTo: false).get();
        final list = snap.docs.map(AdminAlert.fromDoc).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      } catch (_) {
        return [];
      }
    }
  }

  Future<int> getUnresolvedAlertsCount() async {
    try {
      final snap =
          await _alerts.where('resolved', isEqualTo: false).count().get();
      return snap.count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> resolveAlert(String alertId) async {
    await _alerts.doc(alertId).update({'resolved': true});
  }

  // ── User status ───────────────────────────────────────────────────────

  Future<void> changeUserStatus(String uid, String status) async {
    await _users.doc(uid).update({'status': status});
    // Keep isBlockedByAdmin in sync
    if (status == 'blocked') {
      await _users.doc(uid).update({'isBlockedByAdmin': true});
    } else if (status == 'active') {
      await _users.doc(uid).update({'isBlockedByAdmin': false});
    }
  }

  Future<int> getFlaggedUsersCount() async {
    try {
      final snap =
          await _users.where('status', isEqualTo: 'flagged').count().get();
      return snap.count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<int> getWhatsAppUsersCount() async {
    try {
      final snap =
          await _users.where('createdVia', isEqualTo: 'whatsapp').count().get();
      return snap.count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // ── No-show marking ───────────────────────────────────────────────────

  // Returns past reservations (last [days] days) not yet marked as no_show,
  // sorted most recent first.
  Future<List<Reservation>> getPastReservations({int days = 7}) async {
    try {
      final cutoff = DateTime.now().subtract(Duration(days: days));
      final now = DateTime.now();
      final snap = await _reservations.get();

      final list = snap.docs
          .map((d) => Reservation.fromMap(ReservationService.tsMap(d.data())))
          .where((r) =>
              r.date.isBefore(now) &&
              r.date.isAfter(cutoff) &&
              r.state != 'no_show' &&
              r.state != 'cancelled')
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      return list;
    } catch (e) {
      return [];
    }
  }

  // Mark a reservation as no-show and update the user's stats.
  Future<void> markNoShow({
    required String reservationId,
    required String userId,
    required String reason,
  }) async {
    final batch = _db.batch();

    // 1. Mark reservation
    batch.update(_reservations.doc(reservationId), {
      'state': 'no_show',
      'noShowReason': reason,
      'noShowAt': FieldValue.serverTimestamp(),
    });

    // 2. Find and update user (userId can be a UUID or a phone number)
    final userRef = await _resolveUserRef(userId);
    if (userRef != null) {
      batch.update(userRef, {
        'noShowCount': FieldValue.increment(1),
        'credits': FieldValue.increment(-1), // deduct 1 credit (min handled app-side)
      });

      // 3. Append wallet ledger entry
      final ledgerRef = _db.collection('wallet_ledger').doc();
      batch.set(ledgerRef, {
        'uid': userRef.id,
        'type': 'debit',
        'amount': -1,
        'reason': 'no_show',
        'reservationId': reservationId,
        'note': reason,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  // userId can be a Firestore UUID or a WhatsApp phone number
  Future<DocumentReference<Map<String, dynamic>>?> _resolveUserRef(
      String userId) async {
    // Try direct lookup first (UUID)
    final direct = await _users.doc(userId).get();
    if (direct.exists) return direct.reference;

    // Try phone number variants
    for (final phone in _phoneVariants(userId)) {
      final snap =
          await _users.where('phone', isEqualTo: phone).limit(1).get();
      if (snap.docs.isNotEmpty) return snap.docs.first.reference;
    }
    return null;
  }

  List<String> _phoneVariants(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final variants = <String>{raw};
    if (digits.startsWith('212') && digits.length >= 11) {
      variants.add('+$digits');
      variants.add(digits);
    }
    return variants.toList();
  }
}
