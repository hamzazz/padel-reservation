class Reservation {
  final String id;
  final String userId;
  final String courtId;
  final String courtName;
  final DateTime date;
  final String timeSlot;
  final String playerName;
  final int numberOfPlayers;
  final double totalPrice;
  final DateTime createdAt;
  final String source;      // 'app' | 'whatsapp'
  final String state;       // 'confirmed' | 'cancelled' | 'no_show'
  final String? phoneNumber; // set for whatsapp reservations

  Reservation({
    required this.id,
    required this.userId,
    required this.courtId,
    required this.courtName,
    required this.date,
    required this.timeSlot,
    required this.playerName,
    required this.numberOfPlayers,
    required this.totalPrice,
    required this.createdAt,
    this.source = 'app',
    this.state = 'confirmed',
    this.phoneNumber,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'courtId': courtId,
      'courtName': courtName,
      'date': date.toIso8601String(),
      'timeSlot': timeSlot,
      'playerName': playerName,
      'numberOfPlayers': numberOfPlayers,
      'totalPrice': totalPrice,
      'createdAt': createdAt.toIso8601String(),
      'source': source,
      'state': state,
      if (phoneNumber != null) 'phoneNumber': phoneNumber,
    };
  }

  factory Reservation.fromMap(Map<String, dynamic> map) {
    return Reservation(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      courtId: map['courtId'] ?? '',
      courtName: map['courtName'] ?? '',
      date: DateTime.parse(map['date']),
      timeSlot: map['timeSlot'] ?? '',
      playerName: map['playerName'] ?? '',
      numberOfPlayers: (map['numberOfPlayers'] as int?) ?? 2,
      totalPrice: (map['totalPrice'] as num?)?.toDouble() ?? 0,
      createdAt: DateTime.parse(map['createdAt']),
      source: map['source'] as String? ?? 'app',
      state: map['state'] as String? ?? 'confirmed',
      phoneNumber: map['phoneNumber'] as String?,
    );
  }
}

const List<String> timeSlots = [
  '08:00 - 09:30',
  '09:30 - 11:00',
  '11:00 - 12:30',
  '14:00 - 15:30',
  '15:30 - 17:00',
  '17:00 - 18:30',
  '18:30 - 20:00',
  '20:00 - 21:30',
  '21:30 - 23:00',
];
