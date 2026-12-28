import 'package:flutter/material.dart';

/// Bi-directional registry mapping stable string keys stored in Firestore
/// to constant [IconData] instances so release builds preserve icon glyphs
/// during tree-shaking.
class PresetIconRegistry {
  static const Map<String, IconData> _icons = {
    // Photo a Day presets
    'pets': Icons.pets_rounded,
    'park': Icons.park_rounded,
    'local_cafe': Icons.local_cafe_rounded,
    'wb_twilight': Icons.wb_twilight_rounded,
    'celebration': Icons.celebration_rounded,
    'menu_book': Icons.menu_book_rounded,
    // Vision Board presets
    'flight_takeoff': Icons.flight_takeoff_rounded,
    'self_improvement': Icons.self_improvement_rounded,
    'bakery_dining': Icons.bakery_dining_rounded,
    'music_note': Icons.music_note_rounded,
    'palette': Icons.palette_outlined,
    // Scrapbooking presets & stickers
    'camera_alt': Icons.camera_alt_outlined,
    'eco': Icons.eco_rounded,
    'star': Icons.star_rounded,
    'favorite': Icons.favorite_rounded,
    'auto_awesome': Icons.auto_awesome,
    'coffee': Icons.coffee_rounded,
    'local_post_office': Icons.local_post_office_outlined,
  };

  static final Map<int, String> _codePointToKey = {
    for (final entry in _icons.entries) entry.value.codePoint: entry.key,
  };

  /// Returns the [IconData] for a stored [key], or `null` if missing/unknown.
  static IconData? fromKey(String? key) {
    if (key == null || key.isEmpty) return null;
    return _icons[key];
  }

  /// Returns the stable Firestore key for an [IconData], or `null` if unknown.
  static String? toKey(IconData? icon) {
    if (icon == null) return null;
    return _codePointToKey[icon.codePoint];
  }

  /// All registered icon keys.
  static Iterable<String> get keys => _icons.keys;
}
