import 'package:cloud_firestore/cloud_firestore.dart';

class NormalizedPoint {
  final double x;
  final double y;

  const NormalizedPoint(this.x, this.y);

  factory NormalizedPoint.fromMap(Map<String, dynamic> d) => NormalizedPoint(
    (d['x'] as num?)?.toDouble() ?? 0.0,
    (d['y'] as num?)?.toDouble() ?? 0.0,
  );

  Map<String, dynamic> toMap() => {
    'x': double.parse(x.toStringAsFixed(4)),
    'y': double.parse(y.toStringAsFixed(4)),
  };
}

class ScrapbookStrokeModel {
  /// Matches Firestore rule limit (`points.size() <= 1000`).
  static const int maxPointsPerStroke = 1000;

  final String id;
  final List<NormalizedPoint> points;
  final int colorValue;
  final double strokeWidth;
  final int order;
  final DateTime createdAt;

  ScrapbookStrokeModel({
    required this.id,
    required List<NormalizedPoint> points,
    required this.colorValue,
    required this.strokeWidth,
    this.order = 0,
    required this.createdAt,
  }) : points = _capPoints(points);

  /// Downsamples strokes exceeding [maxPointsPerStroke] while keeping the
  /// start and end points intact.
  static List<NormalizedPoint> _capPoints(List<NormalizedPoint> input) {
    if (input.length <= maxPointsPerStroke) {
      return List<NormalizedPoint>.from(input);
    }
    final result = <NormalizedPoint>[];
    final step = (input.length - 1) / (maxPointsPerStroke - 1);
    for (int i = 0; i < maxPointsPerStroke - 1; i++) {
      result.add(input[(i * step).round()]);
    }
    result.add(input.last);
    return result;
  }

  factory ScrapbookStrokeModel.fromMap(String id, Map<String, dynamic> d) {
    final rawPoints = (d['points'] as List<dynamic>?) ?? const [];
    final points = <NormalizedPoint>[];
    for (final p in rawPoints) {
      if (p is Map<String, dynamic>) {
        points.add(NormalizedPoint.fromMap(p));
      } else if (p is Map) {
        points.add(NormalizedPoint.fromMap(Map<String, dynamic>.from(p)));
      }
    }
    return ScrapbookStrokeModel(
      id: id,
      points: points,
      colorValue: (d['colorValue'] as num?)?.toInt() ?? 0xFF1F1D1A,
      strokeWidth: ((d['strokeWidth'] as num?)?.toDouble() ?? 2.5).clamp(0.5, 40.0),
      order: (d['order'] as num?)?.toInt() ?? 0,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  factory ScrapbookStrokeModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return ScrapbookStrokeModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'points': points.map((p) => p.toMap()).toList(),
    'colorValue': colorValue,
    'strokeWidth': strokeWidth.clamp(0.5, 40.0),
    'order': order,
    'createdAt': Timestamp.fromDate(createdAt),
  };
}
