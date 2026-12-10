enum BookingStatus { confirmed, cancelled }

class StayBooking {
  const StayBooking({
    required this.id,
    required this.propertyId,
    required this.confirmationCode,
    required this.checkIn,
    required this.checkOut,
    required this.guestCount,
    required this.guestName,
    required this.guestEmail,
    required this.nightlyRate,
    required this.cleaningFee,
    required this.taxes,
    required this.total,
    required this.createdAt,
    this.status = BookingStatus.confirmed,
  });

  final String id;
  final String propertyId;
  final String confirmationCode;
  final DateTime checkIn;
  final DateTime checkOut;
  final int guestCount;
  final String guestName;
  final String guestEmail;
  final double nightlyRate;
  final double cleaningFee;
  final double taxes;
  final double total;
  final DateTime createdAt;
  final BookingStatus status;

  int get nights => checkOut.difference(checkIn).inDays;

  bool get isUpcoming {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime checkoutDay = DateTime(
      checkOut.year,
      checkOut.month,
      checkOut.day,
    );
    return status == BookingStatus.confirmed && !checkoutDay.isBefore(today);
  }

  bool get isPast => status == BookingStatus.confirmed && !isUpcoming;

  StayBooking copyWith({BookingStatus? status}) {
    return StayBooking(
      id: id,
      propertyId: propertyId,
      confirmationCode: confirmationCode,
      checkIn: checkIn,
      checkOut: checkOut,
      guestCount: guestCount,
      guestName: guestName,
      guestEmail: guestEmail,
      nightlyRate: nightlyRate,
      cleaningFee: cleaningFee,
      taxes: taxes,
      total: total,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }

  Map<String, Object> toJson() => <String, Object>{
    'id': id,
    'propertyId': propertyId,
    'confirmationCode': confirmationCode,
    'checkIn': checkIn.toIso8601String(),
    'checkOut': checkOut.toIso8601String(),
    'guestCount': guestCount,
    'guestName': guestName,
    'guestEmail': guestEmail,
    'nightlyRate': nightlyRate,
    'cleaningFee': cleaningFee,
    'taxes': taxes,
    'total': total,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
  };

  factory StayBooking.fromJson(Map<String, Object?> json) {
    final String storedStatus = json['status'] as String? ?? 'confirmed';
    return StayBooking(
      id: json['id']! as String,
      propertyId: json['propertyId']! as String,
      confirmationCode: json['confirmationCode']! as String,
      checkIn: DateTime.parse(json['checkIn']! as String),
      checkOut: DateTime.parse(json['checkOut']! as String),
      guestCount: json['guestCount']! as int,
      guestName: json['guestName']! as String,
      guestEmail: json['guestEmail']! as String,
      nightlyRate: (json['nightlyRate']! as num).toDouble(),
      cleaningFee: (json['cleaningFee']! as num).toDouble(),
      taxes: (json['taxes']! as num).toDouble(),
      total: (json['total']! as num).toDouble(),
      createdAt: DateTime.parse(json['createdAt']! as String),
      status: BookingStatus.values.firstWhere(
        (BookingStatus value) => value.name == storedStatus,
        orElse: () => BookingStatus.confirmed,
      ),
    );
  }
}
