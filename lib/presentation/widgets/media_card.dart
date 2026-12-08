import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../../data/models.dart';

class MediaCard extends StatelessWidget {
  const MediaCard({
    super.key,
    required this.item,
    required this.thumbnailUrl,
    required this.selected,
    required this.onTap,
    this.playlistNames,
  });

  final MediaItem item;
  final String? thumbnailUrl;
  final bool selected;
  final VoidCallback onTap;
  final String? playlistNames;

  @override
  Widget build(BuildContext context) {
    final overlay = item.kind == MediaKind.video;
    final preview = _Preview(item: item, thumbnailUrl: thumbnailUrl);
    final details = _buildDetails(overlay: overlay);
    return RepaintBoundary(
      child: Material(
        color: AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppColors.gold : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: overlay
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    preview,
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ColoredBox(
                        color: const Color(0x99000000),
                        child: details,
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: preview),
                    details,
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildDetails({required bool overlay}) {
    final secondaryColor = overlay
        ? const Color(0xFFF2F2F2)
        : AppColors.textMuted;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, overlay ? 6 : 10, 12, overlay ? 6 : 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: overlay ? Colors.white : null,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  item.sizeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: secondaryColor),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  item.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: overlay ? secondaryColor : AppColors.cyan,
                  ),
                ),
              ),
            ],
          ),
          if (playlistNames case final names?) ...[
            const SizedBox(height: 4),
            Tooltip(
              message: names,
              child: Text(
                names,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: secondaryColor),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.item, required this.thumbnailUrl});

  final MediaItem item;
  final String? thumbnailUrl;

  @override
  Widget build(BuildContext context) {
    final fallbackIcon = switch (item.kind) {
      MediaKind.video => Icons.play_circle_fill,
      MediaKind.image => Icons.image,
      MediaKind.audio => Icons.music_note,
      MediaKind.usb => Icons.usb,
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: const Color(0xFF101820),
          child: thumbnailUrl == null || item.kind == MediaKind.audio
              ? Icon(
                  fallbackIcon,
                  size: 54,
                  color: AppColors.gold.withValues(alpha: 0.75),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
                    final cacheWidth = (constraints.maxWidth * pixelRatio)
                        .round()
                        .clamp(1, 1600)
                        .toInt();
                    return Image.network(
                      thumbnailUrl!,
                      fit: BoxFit.cover,
                      cacheWidth: cacheWidth,
                      filterQuality: FilterQuality.low,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => Icon(
                        fallbackIcon,
                        size: 54,
                        color: AppColors.gold.withValues(alpha: 0.75),
                      ),
                    );
                  },
                ),
        ),
        Positioned(
          right: 9,
          top: item.kind == MediaKind.video ? 9 : null,
          bottom: item.kind == MediaKind.video ? null : 9,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                item.kind == MediaKind.image
                    ? Icons.open_in_full
                    : Icons.play_arrow,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
