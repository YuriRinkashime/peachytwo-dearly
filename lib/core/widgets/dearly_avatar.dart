import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/onboarding/domain/couple_models.dart';
import '../storage/dearly_cached_image.dart';
import '../storage/dearly_media_service.dart';
import '../theme/dearly_theme.dart';

/// Displays a user's custom uploaded profile photo from `dearly-media` when
/// set, cleanly falling back to their preset pastel emoji avatar.
class DearlyAvatar extends ConsumerWidget {
  const DearlyAvatar({
    super.key,
    required this.avatarUrl,
    this.size = 48,
    this.borderWidth = 1.4,
    this.fallbackPreset,
  });

  final String? avatarUrl;
  final double size;
  final double borderWidth;
  final AvatarPreset? fallbackPreset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final preset = fallbackPreset ?? AvatarPreset.fromStorageValue(avatarUrl);
    final isCustom = DearlyMediaService.isCustomStoragePath(avatarUrl);
    final signedUrlAsync = isCustom
        ? ref.watch(signedMediaUrlProvider(avatarUrl))
        : const AsyncData<String?>(null);
    final signedUrl = signedUrlAsync.asData?.value;

    final emojiContent = Center(
      child: Text(
        preset.emoji,
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: size * 0.5, height: 1.15),
      ),
    );

    if (!isCustom || signedUrl == null || signedUrl.isEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: preset.tint,
          shape: BoxShape.circle,
          border: Border.all(color: palette.cardBorder, width: borderWidth),
        ),
        alignment: Alignment.center,
        child: emojiContent,
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: preset.tint,
        shape: BoxShape.circle,
        border: Border.all(color: palette.cardBorder, width: borderWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: DearlyCachedImage(
        imageUrl: signedUrl,
        storagePath: avatarUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        memCacheWidth: DearlyCachedImage.avatarMemCacheWidth,
        placeholder: emojiContent,
        errorWidget: emojiContent,
      ),
    );
  }
}
