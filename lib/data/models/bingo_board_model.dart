import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class BingoCellModel {
  final String text;
  final bool isStarred;

  const BingoCellModel({
    this.text = '',
    this.isStarred = false,
  });

  factory BingoCellModel.fromMap(Map<String, dynamic> d) {
    return BingoCellModel(
      text: (d['text'] as String?) ?? '',
      isStarred: (d['isStarred'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
    'text': text,
    'isStarred': isStarred,
  };

  BingoCellModel copyWith({
    String? text,
    bool? isStarred,
  }) {
    return BingoCellModel(
      text: text ?? this.text,
      isStarred: isStarred ?? this.isStarred,
    );
  }
}

class BingoBoardModel {
  static const int gridSize = 5;
  static const int cellCount = gridSize * gridSize;
  static const String kindYear = 'year';
  static const String kindMonth = 'month';

  final String id;
  final String kind; // 'year' | 'month'
  final String periodKey; // '2026' or '2026-12'
  final List<BingoCellModel> cells;
  final DateTime updatedAt;

  BingoBoardModel({
    required this.id,
    required this.kind,
    required this.periodKey,
    required List<BingoCellModel> cells,
    DateTime? updatedAt,
  }) : cells = normalizeCells(cells),
       updatedAt = updatedAt ?? DateTime.now();

  static String docIdFor(String kind, String periodKey) => '${kind}_$periodKey';

  static String yearKeyFor(int year) => '$year';

  static String monthKeyFor(DateTime date) => DateFormat('yyyy-MM').format(date);

  /// Guarantees a fixed 25-cell list regardless of malformed/partial data.
  static List<BingoCellModel> normalizeCells(List<BingoCellModel> input) {
    if (input.length == cellCount) return List<BingoCellModel>.from(input);
    return List<BingoCellModel>.generate(
      cellCount,
      (i) => i < input.length ? input[i] : const BingoCellModel(),
    );
  }

  static List<BingoCellModel> emptyCells() =>
      List<BingoCellModel>.generate(cellCount, (_) => const BingoCellModel());

  /// Counts completed 5-in-a-row lines (rows, columns, and both diagonals).
  int get completedBingos {
    int count = 0;
    for (int r = 0; r < gridSize; r++) {
      if (List.generate(gridSize, (c) => cells[r * gridSize + c].isStarred)
          .every((v) => v)) {
        count++;
      }
    }
    for (int c = 0; c < gridSize; c++) {
      if (List.generate(gridSize, (r) => cells[r * gridSize + c].isStarred)
          .every((v) => v)) {
        count++;
      }
    }
    if (List.generate(gridSize, (i) => cells[i * gridSize + i].isStarred)
        .every((v) => v)) {
      count++;
    }
    if (List.generate(
      gridSize,
      (i) => cells[i * gridSize + (gridSize - 1 - i)].isStarred,
    ).every((v) => v)) {
      count++;
    }
    return count;
  }

  factory BingoBoardModel.fromMap(String id, Map<String, dynamic> d) {
    final rawCells = (d['cells'] as List<dynamic>?) ?? const [];
    final parsedCells = rawCells
        .map((e) => e is Map<String, dynamic>
            ? BingoCellModel.fromMap(e)
            : e is Map
                ? BingoCellModel.fromMap(Map<String, dynamic>.from(e))
                : const BingoCellModel())
        .toList();
    final kind = (d['kind'] == kindYear || d['kind'] == kindMonth)
        ? d['kind'] as String
        : (id.startsWith('${kindYear}_') ? kindYear : kindMonth);
    final periodKey = (d['periodKey'] as String?) ??
        id.replaceFirst('${kind}_', '');
    return BingoBoardModel(
      id: id,
      kind: kind,
      periodKey: periodKey,
      cells: parsedCells,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  factory BingoBoardModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return BingoBoardModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'kind': kind,
    'periodKey': periodKey,
    'cells': normalizeCells(cells).map((c) => c.toMap()).toList(),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  BingoBoardModel copyWith({
    String? id,
    String? kind,
    String? periodKey,
    List<BingoCellModel>? cells,
    DateTime? updatedAt,
  }) {
    return BingoBoardModel(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      periodKey: periodKey ?? this.periodKey,
      cells: cells ?? this.cells,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
