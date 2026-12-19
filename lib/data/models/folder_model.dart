import 'package:cloud_firestore/cloud_firestore.dart';

class FolderModel {
  final String id;
  final String name;
  final int colorValue; // stored as int (Color.value)
  final DateTime createdAt;

  FolderModel({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.createdAt,
  });

  factory FolderModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return FolderModel(
      id: doc.id,
      name: d['name'] ?? '',
      colorValue: d['colorValue'] ?? 0xFF9C5DE3,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'name': name,
    'colorValue': colorValue,
    'createdAt': Timestamp.fromDate(createdAt),
  };
}
