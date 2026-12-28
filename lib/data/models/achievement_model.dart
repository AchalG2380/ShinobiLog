import 'package:cloud_firestore/cloud_firestore.dart';

class AchievementModel {
  final String id;
  final String text;
  final DateTime createdAt;
  final int colorValue;
  final double tilt;

  const AchievementModel({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.colorValue,
    this.tilt = 0.0,
  });

  factory AchievementModel.fromMap(String id, Map<String, dynamic> d) {
    return AchievementModel(
      id: id,
      text: (d['text'] as String?) ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      colorValue: (d['colorValue'] as num?)?.toInt() ?? 0xFFFFF3B0,
      tilt: (d['tilt'] as num?)?.toDouble() ?? 0.0,
    );
  }

  factory AchievementModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return AchievementModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'text': text,
    'createdAt': Timestamp.fromDate(createdAt),
    'colorValue': colorValue,
    'tilt': tilt,
  };

  AchievementModel copyWith({
    String? id,
    String? text,
    DateTime? createdAt,
    int? colorValue,
    double? tilt,
  }) {
    return AchievementModel(
      id: id ?? this.id,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      colorValue: colorValue ?? this.colorValue,
      tilt: tilt ?? this.tilt,
    );
  }
}
