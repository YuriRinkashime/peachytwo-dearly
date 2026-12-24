import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_provider.dart';

/// Shared helper for private `dearly-media` uploads, deletions, and cached
/// signed URLs.
///
/// Uses `image_picker`'s built-in `maxWidth: 1080` and `imageQuality: 75`
/// compression so no extra native compression plugins are needed on SDK 37.
class DearlyMediaService {
  DearlyMediaService(this._client, {ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  static const String bucket = 'dearly-media';
  static const int maxBytes = 5 * 1024 * 1024; // 5MB bucket limit
  static const Duration signedUrlTtl = Duration(hours: 1);

  final SupabaseClient _client;
  final ImagePicker _picker;

  final Map<String, _CachedSignedUrl> _urlCache = {};

  static bool isCustomStoragePath(String? value) {
    if (value == null || value.isEmpty) return false;
    return value.startsWith('avatars/') ||
        value.startsWith('monthsary/') ||
        value.startsWith('memories/') ||
        value.startsWith('chat/');
  }

  /// Picks a compressed image from the device gallery or camera.
  Future<XFile?> pickCompressedImage({
    ImageSource source = ImageSource.gallery,
  }) {
    return _picker.pickImage(
      source: source,
      maxWidth: 1080,
      imageQuality: 75,
    );
  }

  Future<String> uploadAvatar({
    required String userId,
    required XFile file,
  }) async {
    final bytes = await file.readAsBytes();
    _validateSize(bytes);
    final (ext, mime) = _resolveImageType(file.path);
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final path = 'avatars/$userId/pfp_$ts.$ext';

    await _client.storage.from(bucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: mime, upsert: true),
    );
    _urlCache.remove(path);
    return path;
  }

  Future<String> uploadMonthsaryPhoto({
    required String coupleId,
    required String entryId,
    required XFile file,
  }) async {
    final bytes = await file.readAsBytes();
    _validateSize(bytes);
    final (ext, mime) = _resolveImageType(file.path);
    final ts = DateTime.now().toUtc().millisecondsSinceEpoch;
    final path = 'monthsary/$coupleId/${entryId}_$ts.$ext';

    await _client.storage.from(bucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: mime, upsert: false),
    );
    _urlCache.remove(path);
    return path;
  }

  Future<String> uploadMemoryPhoto({
    required String coupleId,
    required XFile file,
  }) async {
    final bytes = await file.readAsBytes();
    _validateSize(bytes);
    final (ext, mime) = _resolveImageType(file.path);
    final ts = DateTime.now().toUtc().microsecondsSinceEpoch;
    final path = 'memories/$coupleId/mem_$ts.$ext';

    await _client.storage.from(bucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: mime, upsert: false),
    );
    _urlCache.remove(path);
    return path;
  }

  Future<String> uploadChatPhoto({
    required String coupleId,
    required XFile file,
  }) async {
    final bytes = await file.readAsBytes();
    _validateSize(bytes);
    final (ext, mime) = _resolveImageType(file.path);
    final ts = DateTime.now().toUtc().microsecondsSinceEpoch;
    final path = 'chat/$coupleId/msg_$ts.$ext';

    await _client.storage.from(bucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: mime, upsert: false),
    );
    _urlCache.remove(path);
    return path;
  }

  Future<void> deleteObject(String storagePath) async {
    if (!isCustomStoragePath(storagePath)) return;
    _urlCache.remove(storagePath);
    await _client.storage.from(bucket).remove([storagePath]);
  }

  Future<String?> getSignedUrl(String? storagePath) async {
    if (!isCustomStoragePath(storagePath)) return null;
    final path = storagePath!;
    final cached = _urlCache[path];
    if (cached != null && !cached.isExpiringSoon) {
      return cached.url;
    }
    final signed = await _client.storage
        .from(bucket)
        .createSignedUrl(path, signedUrlTtl.inSeconds);
    _urlCache[path] = _CachedSignedUrl(
      url: signed,
      expiresAt: DateTime.now().toUtc().add(signedUrlTtl),
    );
    return signed;
  }

  void _validateSize(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw StateError('Selected image appears to be empty.');
    }
    if (bytes.length > maxBytes) {
      throw StateError('Image is larger than 5MB. Please pick a smaller photo.');
    }
  }

  (String, String) _resolveImageType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return ('png', 'image/png');
    if (lower.endsWith('.webp')) return ('webp', 'image/webp');
    return ('jpg', 'image/jpeg');
  }
}

class _CachedSignedUrl {
  const _CachedSignedUrl({required this.url, required this.expiresAt});

  final String url;
  final DateTime expiresAt;

  bool get isExpiringSoon =>
      expiresAt.isBefore(DateTime.now().toUtc().add(const Duration(minutes: 5)));
}

final dearlyMediaServiceProvider = Provider<DearlyMediaService?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return DearlyMediaService(client);
});

/// Resolves a signed URL for any `dearly-media` storage path, returning `null`
/// cleanly when offline, unconfigured, or for preset emoji avatars.
final signedMediaUrlProvider = FutureProvider.family<String?, String?>(
  (ref, storagePath) async {
    if (!DearlyMediaService.isCustomStoragePath(storagePath)) return null;
    final service = ref.watch(dearlyMediaServiceProvider);
    if (service == null) return null;
    try {
      return await service.getSignedUrl(storagePath);
    } catch (_) {
      return null;
    }
  },
);
