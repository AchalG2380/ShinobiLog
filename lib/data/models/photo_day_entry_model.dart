import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class PhotoDayEntryModel {
  final String dateKey; // yyyy-MM-dd (also used as Firestore doc ID)
  final DateTime date;
  final String? imageUrl;
  final String? storagePath;
  final int? placeholderColorValue;
  final String? placeholderIconKey;
  final String? caption;
  final DateTime updatedAt;

  const PhotoDayEntryModel({
    required this.dateKey,
    required this.date,
    this.imageUrl,
    this.storagePath,
    this.placeholderColorValue,
    this.placeholderIconKey,
    this.caption,
    required this.updatedAt,
  });

  static String dateKeyFor(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  static DateTime normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  factory PhotoDayEntryModel.fromMap(String docId, Map<String, dynamic> d) {
    final date = (d['date'] as Timestamp?)?.toDate() ?? DateTime.now();
    return PhotoDayEntryModel(
      dateKey: (d['dateKey'] as String?) ?? docId,
      date: normalizeDate(date),
      imageUrl: d['imageUrl'] as String?,
      storagePath: d['storagePath'] as String?,
      placeholderColorValue: (d['placeholderColorValue'] as num?)?.toInt(),
      placeholderIconKey: d['placeholderIconKey'] as String?,
      caption: d['caption'] as String?,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? date,
    );
  }

  factory PhotoDayEntryModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return PhotoDayEntryModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'dateKey': dateKey,
    'date': Timestamp.fromDate(normalizeDate(date)),
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (storagePath != null) 'storagePath': storagePath,
    if (placeholderColorValue != null)
      'placeholderColorValue': placeholderColorValue,
    if (placeholderIconKey != null) 'placeholderIconKey': placeholderIconKey,
    if (caption != null) 'caption': caption,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  PhotoDayEntryModel copyWith({
    String? dateKey,
    DateTime? date,
    String? imageUrl,
    String? storagePath,
    int? placeholderColorValue,
    String? placeholderIconKey,
    String? caption,
    DateTime? updatedAt,
  }) {
    return PhotoDayEntryModel(
      dateKey: dateKey ?? this.dateKey,
      date: date ?? this.date,
      imageUrl: imageUrl ?? this.imageUrl,
      storagePath: storagePath ?? this.storagePath,
      placeholderColorValue:
          placeholderColorValue ?? this.placeholderColorValue,
      placeholderIconKey: placeholderIconKey ?? this.placeholderIconKey,
      caption: caption ?? this.caption,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
