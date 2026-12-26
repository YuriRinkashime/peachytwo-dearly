import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/onboarding/domain/couple_models.dart';
import '../storage/dearly_cached_image.dart';
import '../storage/dearly_media_service.dart';
import '../theme/dearly_theme.dart';
import 'dearly_preset_avatars.dart';
import 'profile_preview_sheet.dart';

/// Displays a user's custom uploaded profile photo from `dearly-media` when
/// set, cleanly falling back to their preset illustrated avatar.
///
/// Pass [onTap] or [profilePreview] to enable tap-to-view profile sheets.
class DearlyAvatar extends ConsumerWidget {
  const DearlyAvatar({
    super.key,
    required this.avatarUrl,
    this.size = 48,
    this.borderWidth = 1.4,
    this.fallbackPreset,
    this.onTap,
    this.profilePreview,
  });

  final String? avatarUrl;
  final double size;
  final double borderWidth;
  final AvatarPreset? fallbackPreset;
  final VoidCallback? onTap;
  final ProfilePreviewData? profilePreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final preset = fallbackPreset ?? AvatarPreset.fromStorageValue(avatarUrl);
    final isCustom = DearlyMediaService.isCustomStoragePath(avatarUrl);
    final signedUrlAsync = isCustom
        ? ref.watch(signedMediaUrlProvider(avatarUrl))
        : const AsyncData<String?>(null);
    final signedUrl = signedUrlAsync.asData?.value;

    final illustration = DearlyPresetAvatar(preset: preset, size: size);
    final avatarWidget = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: preset.tint,
        border: Border.all(color: palette.cardBorder, width: borderWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: signedUrl == null || signedUrl.isEmpty
          ? illustration
          : DearlyCachedImage(
              imageUrl: signedUrl,
              storagePath: avatarUrl,
              width: size,
              height: size,
              fit: BoxFit.cover,
              memCacheWidth: DearlyCachedImage.avatarMemCacheWidth,
              placeholder: illustration,
              errorWidget: illustration,
            ),
    );

    final effectiveOnTap =
        onTap ??
        (profilePreview != null
            ? () {
                context.selectionFeedback();
                ProfilePreviewSheet.show(context, data: profilePreview!);
              }
            : null);

    if (effectiveOnTap == null) return avatarWidget;

    return Semantics(
      button: true,
      label: profilePreview != null
          ? 'View ${profilePreview!.nickname}\'s profile'
          : 'View profile',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: effectiveOnTap,
        child: avatarWidget,
      ),
    );
  }
}
