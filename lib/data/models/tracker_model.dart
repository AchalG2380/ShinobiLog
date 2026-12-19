import 'package:cloud_firestore/cloud_firestore.dart';

enum TrackerType {
  daily,
  log,
  revision,
}

enum ColumnType {
  text,
  number,
  toggle,
  date,
  rating,
  sublist,
}

class TrackerColumn {
  final String id;
  final String name;
  final ColumnType type;
  final int order;
  final bool showInSummary;
  final bool autoSum;

  TrackerColumn({
    required this.id,
    required this.name,
    required this.type,
    required this.order,
    this.showInSummary = true,
    this.autoSum = false,
  });

  factory TrackerColumn.fromMap(Map<String, dynamic> map) {
    return TrackerColumn(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      type: ColumnType.values.firstWhere(
        (e) => e.name == (map['type'] ?? 'text'),
        orElse: () => ColumnType.text,
      ),
      order: map['order'] ?? 0,
      showInSummary: map['showInSummary'] ?? true,
      autoSum: map['autoSum'] ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'type': type.name,
        'order': order,
        'showInSummary': showInSummary,
        'autoSum': autoSum,
      };
}

class TrackerModel {
  final String id;
  final String name;
  final String description;
  final TrackerType type;
  final DateTime createdAt;
  final List<TrackerColumn> columns;

  TrackerModel({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.createdAt,
    required this.columns,
  });

  factory TrackerModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final columnsList = (data['columns'] as List<dynamic>?) ?? [];
    
    return TrackerModel(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      type: TrackerType.values.firstWhere(
        (e) => e.name == (data['type'] ?? 'daily'),
        orElse: () => TrackerType.daily,
      ),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      columns: columnsList
          .map((c) => TrackerColumn.fromMap(c as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order)),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'description': description,
        'type': type.name,
        'createdAt': Timestamp.fromDate(createdAt),
        'columns': columns.map((c) => c.toMap()).toList(),
      };
}
