import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/storage/dearly_cached_image.dart';
import '../../../../core/storage/dearly_media_service.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/photo_preview.dart';
import '../../../home/domain/dashboard_models.dart' show formatShortDate;
import '../../domain/doodle_models.dart';
import 'doodle_pad_sheet.dart';

/// Cozy "Latest Doodle" mini-card on the Home dashboard.
///
/// Tapping the artwork opens the fullscreen root viewer; tapping "Draw" /
/// "Draw Reply" opens [DoodlePadSheet] on the root navigator.
class LatestDoodleHomeCard extends ConsumerWidget {
  const LatestDoodleHomeCard({
    super.key,
    required this.doodle,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
  });

  final CoupleDoodle? doodle;
  final String? myUserId;
  final String myName;
  final String partnerName;

  Future<void> _openDrawSheet(BuildContext context) async {
    final sent = await DoodlePadSheet.show(
      context,
      initialDestination: DoodleDestination.both,
      title: doodle == null ? 'Draw for $partnerName 🎨' : 'Draw a Reply 🎨',
    );
    if (sent == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Doodle shared! 🎨💕')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final current = doodle;

    if (current == null) {
      return PastelCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: palette.surfaceSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.cardBorder),
              ),
              alignment: Alignment.center,
              child: const Text('🎨', style: TextStyle(fontSize: 23)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Draw for $partnerName', style: text.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    'Sketch a tiny heart or cute note to pin right here',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () {
                context.impactFeedback();
                _openDrawSheet(context);
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
              icon: const Icon(Icons.brush_rounded, size: 17),
              label: const Text('Draw'),
            ),
          ],
        ),
      );
    }

    final signedUrlAsync = ref.watch(signedMediaUrlProvider(current.imagePath));
    final signedUrl = signedUrlAsync.asData?.value;
    final authorLabel = current.isAuthoredBy(myUserId) ? myName : partnerName;

    return PastelCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CozyPressScale(
            child: GestureDetector(
              onTap: signedUrl == null
                  ? null
                  : () => PhotoPreview.openFullscreen(
                      context,
                      url: signedUrl,
                      tag: 'home-doodle-${current.id}',
                      storagePath: current.imagePath,
                    ),
              child: Transform.rotate(
                angle: -.062,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Container(
                      width: 104,
                      height: 96,
                      padding: const EdgeInsets.fromLTRB(6, 6, 6, 20),
                      decoration: BoxDecoration(
                        color: palette.cardSurface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: palette.cardBorder),
                        boxShadow: context.dearlyGraphicsQuality.enableShadows
                            ? palette.shadows
                            : null,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: kDoodleCanvasPaperColor,
                          borderRadius: BorderRadius.circular(2),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: signedUrl != null
                            ? DearlyCachedImage(
                                imageUrl: signedUrl,
                                storagePath: current.imagePath,
                                fit: BoxFit.contain,
                                memCacheWidth:
                                    DearlyCachedImage.thumbnailMemCacheWidth,
                              )
                            : Icon(
                                Icons.brush_rounded,
                                color: palette.emphasis,
                              ),
                      ),
                    ),
                    Positioned(
                      top: -6,
                      child: Transform.rotate(
                        angle: .12,
                        child: Container(
                          width: 40,
                          height: 14,
                          color: palette.accentGlow.withValues(alpha: .86),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 4,
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 12,
                        color: palette.primaryDeep,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Latest Doodle', style: text.titleSmall),
                    if (current.pinnedToHome)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceSoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Text(
                          'Pinned 📌',
                          style: text.labelSmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  current.hasCaption
                      ? '“${current.caption}”'
                      : 'Drawn by $authorLabel',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    color: palette.textPrimary,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$authorLabel · ${formatShortDate(current.createdAt.toLocal())}',
                  style: text.bodySmall?.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: 'Draw a reply doodle',
            style: IconButton.styleFrom(
              backgroundColor: palette.surfaceSoft,
              foregroundColor: palette.emphasis,
              minimumSize: const Size(44, 44),
            ),
            onPressed: () {
              context.impactFeedback();
              _openDrawSheet(context);
            },
            icon: const Icon(Icons.brush_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}
