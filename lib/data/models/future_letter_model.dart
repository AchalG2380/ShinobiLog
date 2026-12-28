import 'package:cloud_firestore/cloud_firestore.dart';

/// Persisted model for a sealed letter to the user's future self.
///
/// NOTE on unlockDate & server time-lock:
/// Firestore rules enforce `request.time >= resource.data.unlockDate` before
/// allowing `isOpened` to transition from `false` to `true`, and forbid
/// mutating `body`, `createdAt`, or `unlockDate`. Storing `unlockDate` as
/// UTC midnight of the chosen calendar date keeps server checks consistent
/// across devices while matching date-only semantics.
class FutureLetterModel {
  final String id;
  final String body;
  final DateTime createdAt;
  final DateTime unlockDate;
  final bool isOpened;
  final DateTime? openedAt;
  final int notifId;

  const FutureLetterModel({
    required this.id,
    required this.body,
    required this.createdAt,
    required this.unlockDate,
    this.isOpened = false,
    this.openedAt,
    required this.notifId,
  });

  /// Normalizes a chosen calendar date to UTC start-of-day.
  static DateTime normalizeUnlockDateUtc(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  /// True once the current time has reached the unlock date (UTC day match
  /// or local date match).
  bool isUnlockedAt(DateTime now) {
    final todayLocal = DateTime(now.year, now.month, now.day);
    final unlockLocal = DateTime(unlockDate.year, unlockDate.month, unlockDate.day);
    return !todayLocal.isBefore(unlockLocal);
  }

  bool get isUnlocked => isUnlockedAt(DateTime.now());

  /// True when the UTC server timestamp check (`request.time >= unlockDate`)
  /// is expected to allow marking `isOpened: true`.
  bool canMarkOpenedOnServerAt(DateTime nowUtc) =>
      !nowUtc.toUtc().isBefore(unlockDate.toUtc());

  int daysLeftFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final unlock = DateTime(unlockDate.year, unlockDate.month, unlockDate.day);
    final diff = unlock.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get daysLeft => daysLeftFrom(DateTime.now());

  factory FutureLetterModel.fromMap(String id, Map<String, dynamic> d) {
    final createdAt = (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final unlockDate = (d['unlockDate'] as Timestamp?)?.toDate().toUtc() ??
        normalizeUnlockDateUtc(createdAt.add(const Duration(days: 365)));
    return FutureLetterModel(
      id: id,
      body: (d['body'] as String?) ?? '',
      createdAt: createdAt,
      unlockDate: unlockDate,
      isOpened: (d['isOpened'] as bool?) ?? false,
      openedAt: (d['openedAt'] as Timestamp?)?.toDate(),
      notifId: (d['notifId'] as num?)?.toInt() ?? 0,
    );
  }

  factory FutureLetterModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return FutureLetterModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'body': body,
    'createdAt': Timestamp.fromDate(createdAt),
    'unlockDate': Timestamp.fromDate(normalizeUnlockDateUtc(unlockDate)),
    'isOpened': isOpened,
    if (openedAt != null) 'openedAt': Timestamp.fromDate(openedAt!),
    'notifId': notifId,
  };

  /// Returns a redacted copy without exposing [body] before unlock (for AI/metadata views).
  FutureLetterModel redactedIfLocked({DateTime? now}) {
    if (isUnlockedAt(now ?? DateTime.now())) return this;
    return FutureLetterModel(
      id: id,
      body: '',
      createdAt: createdAt,
      unlockDate: unlockDate,
      isOpened: isOpened,
      openedAt: openedAt,
      notifId: notifId,
    );
  }
}
