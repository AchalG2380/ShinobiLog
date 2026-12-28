import 'package:cloud_firestore/cloud_firestore.dart';

enum ScrapItemKind {
  photo('photo'),
  paperCutout('paperCutout'),
  washiTape('washiTape'),
  sticker('sticker');

  final String value;
  const ScrapItemKind(this.value);

  static ScrapItemKind fromValue(String? value) {
    for (final k in ScrapItemKind.values) {
      if (k.value == value) return k;
    }
    return ScrapItemKind.paperCutout;
  }
}

class ScrapbookItemModel {
  final String id;
  final ScrapItemKind type;
  final double x; // normalized 0..1 (allow slight bleed -0.5..1.5)
  final double y;
  final double scale;
  final double rotation; // radians
  final int zIndex;
  final String text;
  final String? imageUrl;
  final String? storagePath;
  final int colorValue;
  final String? iconKey;
  final DateTime updatedAt;

  const ScrapbookItemModel({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.rotation = 0.0,
    this.zIndex = 0,
    this.text = '',
    this.imageUrl,
    this.storagePath,
    this.colorValue = 0xFFFFF3B0,
    this.iconKey,
    required this.updatedAt,
  });

  factory ScrapbookItemModel.fromMap(String id, Map<String, dynamic> d) {
    return ScrapbookItemModel(
      id: id,
      type: ScrapItemKind.fromValue(d['type'] as String?),
      x: ((d['x'] as num?)?.toDouble() ?? 0.3).clamp(-0.5, 1.5),
      y: ((d['y'] as num?)?.toDouble() ?? 0.3).clamp(-0.5, 1.5),
      scale: ((d['scale'] as num?)?.toDouble() ?? 1.0).clamp(0.2, 5.0),
      rotation: (d['rotation'] as num?)?.toDouble() ?? 0.0,
      zIndex: (d['zIndex'] as num?)?.toInt() ?? 0,
      text: (d['text'] as String?) ?? '',
      imageUrl: d['imageUrl'] as String?,
      storagePath: d['storagePath'] as String?,
      colorValue: (d['colorValue'] as num?)?.toInt() ?? 0xFFFFF3B0,
      iconKey: d['iconKey'] as String?,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  factory ScrapbookItemModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};
    return ScrapbookItemModel.fromMap(doc.id, d);
  }

  Map<String, dynamic> toFirestore() => {
    'type': type.value,
    'x': x.clamp(-0.5, 1.5),
    'y': y.clamp(-0.5, 1.5),
    'scale': scale.clamp(0.2, 5.0),
    'rotation': rotation,
    'zIndex': zIndex,
    'text': text,
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (storagePath != null) 'storagePath': storagePath,
    'colorValue': colorValue,
    if (iconKey != null) 'iconKey': iconKey,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  ScrapbookItemModel copyWith({
    String? id,
    ScrapItemKind? type,
    double? x,
    double? y,
    double? scale,
    double? rotation,
    int? zIndex,
    String? text,
    String? imageUrl,
    String? storagePath,
    int? colorValue,
    String? iconKey,
    DateTime? updatedAt,
  }) {
    return ScrapbookItemModel(
      id: id ?? this.id,
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      scale: scale ?? this.scale,
      rotation: rotation ?? this.rotation,
      zIndex: zIndex ?? this.zIndex,
      text: text ?? this.text,
      imageUrl: imageUrl ?? this.imageUrl,
      storagePath: storagePath ?? this.storagePath,
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
