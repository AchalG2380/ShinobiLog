import 'package:flutter/foundation.dart';

/// Result returned after uploading a user media file.
class UploadedMedia {
  final String url;
  final String storagePath;

  const UploadedMedia({
    required this.url,
    required this.storagePath,
  });
}

/// Exception thrown when cloud media upload is attempted before Firebase Storage
/// is enabled and wired.
class MediaStorageNotConfiguredException implements Exception {
  final String message;
  const MediaStorageNotConfiguredException([
    this.message =
        'Cloud image storage is not configured yet. Enable Firebase Storage '
        '(Blaze plan) and register a FirebaseStorage implementation in '
        'MediaStorageService.instance.',
  ]);

  @override
  String toString() => message;
}

/// Abstract media storage backend for Photo a Day, Vision Board, and Scrapbooking.
///
/// Paths follow the owner-only convention enforced by `storage.rules`:
/// - `users/{uid}/photo_a_day/{yyyy-MM-dd}.jpg`
/// - `users/{uid}/vision_board/{itemId}.jpg`
/// - `users/{uid}/vision_board/exports/{preset}_{ts}.png`
/// - `users/{uid}/scrapbook/{pageId}/{itemId}.jpg`
abstract class MediaStorageService {
  /// Maximum upload size enforced to match `storage.rules` (5 MB).
  static const int maxUploadBytes = 5 * 1024 * 1024;

  /// Active storage backend. Defaults to [UnconfiguredMediaStorageService]
  /// until `firebase_storage` is enabled on the project and injected at startup.
  static MediaStorageService instance = UnconfiguredMediaStorageService();

  bool get isConfigured;

  /// Uploads raw image bytes under `users/{uid}/{folder}/{fileName}`.
  Future<UploadedMedia> uploadImage({
    required String uid,
    required String folder,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  });

  /// Deletes a previously uploaded file. Implementations should ignore
  /// missing-object errors.
  Future<void> deleteByPath(String storagePath);

  /// Helper enforcing client-side size limit before upload.
  static void validateUpload({
    required Uint8List bytes,
    required String contentType,
  }) {
    if (bytes.isEmpty) {
      throw ArgumentError('Image bytes cannot be empty.');
    }
    if (bytes.length > maxUploadBytes) {
      throw ArgumentError(
        'Image exceeds the ${maxUploadBytes ~/ (1024 * 1024)} MB upload limit.',
      );
    }
    if (!contentType.startsWith('image/')) {
      throw ArgumentError('Only image/* content types are allowed.');
    }
  }

  /// Canonical storage path builder matching `storage.rules`.
  static String buildUserPath({
    required String uid,
    required String folder,
    required String fileName,
  }) => 'users/$uid/$folder/$fileName';
}

/// Safe default implementation used while `firebase_storage` is not installed.
/// Keeps all controllers working with placeholder swatches and external URLs
/// on Firebase's Spark plan without crashing.
class UnconfiguredMediaStorageService extends MediaStorageService {
  @override
  bool get isConfigured => false;

  @override
  Future<UploadedMedia> uploadImage({
    required String uid,
    required String folder,
    required String fileName,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    MediaStorageService.validateUpload(bytes: bytes, contentType: contentType);
    throw const MediaStorageNotConfiguredException();
  }

  @override
  Future<void> deleteByPath(String storagePath) async {
    if (storagePath.isEmpty) return;
    debugPrint('MediaStorageService not configured; skipping delete of $storagePath');
  }
}
