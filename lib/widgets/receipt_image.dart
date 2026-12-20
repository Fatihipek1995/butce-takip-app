import 'dart:io';
import 'package:flutter/material.dart';

/// Silinmiş veya bozulmuş fiş dosyalarında çökmeyen güvenli resim bileşeni
class SafeReceiptImage extends StatelessWidget {
  final String imagePath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const SafeReceiptImage({
    super.key,
    required this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final file = File(imagePath);

    Widget content;
    if (!file.existsSync()) {
      content = _buildFallback(theme);
    } else {
      content = Image.file(
        file,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _buildFallback(theme),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }

  Widget _buildFallback(ThemeData theme) {
    return Container(
      width: width,
      height: height,
      color: theme.colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: (height != null && height! < 60) ? 20 : 36,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
          ),
          if (height == null || height! >= 80) ...[
            const SizedBox(height: 6),
            Text(
              'Görsel bulunamadı',
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
