import 'package:cloud_firestore/cloud_firestore.dart';

class BookModel {
  final String id;
  final String title;
  final bool isRead;
  final int spineColorValue;
  final double heightFactor; // 0.78 .. 1.0
  final double width;
  final int order;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BookModel({
    required this.id,
    required this.title,
    required this.isRead,
    required this.spineColorValue,
    this.heightFactor = 0.9,
    this.width = 28.0,
    this.order = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  factory BookModel.fromMap(String id, Map<String, dynamic> d) {
    final createdAt = (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    return BookModel(
      id: id,
      title: (d['title'] as String?) ?? '',
      isRead: (d['isRead'] as bool?) ?? false,
      spineColorValue: (d['spineColorValue'] as num?)?.toInt() ?? 0xFFA3B899,
      heightFactor: ((d['heightFactor'] as num?)?.toDouble() ?? 0.9).clamp(0.5, 1.5),
      width: ((d['width'] as num?)?.toDouble() ?? 28.0).clamp(10.0, 100.0),
      order: (d['order'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? createdAt,
    );
  }

  factory BookModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return BookModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'title': title,
    'isRead': isRead,
    'spineColorValue': spineColorValue,
    'heightFactor': heightFactor.clamp(0.5, 1.5),
    'width': width.clamp(10.0, 100.0),
    'order': order,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  BookModel copyWith({
    String? id,
    String? title,
    bool? isRead,
    int? spineColorValue,
    double? heightFactor,
    double? width,
    int? order,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BookModel(
      id: id ?? this.id,
      title: title ?? this.title,
      isRead: isRead ?? this.isRead,
      spineColorValue: spineColorValue ?? this.spineColorValue,
      heightFactor: heightFactor ?? this.heightFactor,
      width: width ?? this.width,
      order: order ?? this.order,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
