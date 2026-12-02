import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../data/services/pdf_export_service.dart';

Future<void> showPdfExportResultDialog({
  required BuildContext context,
  required PdfExportResult result,
  required Future<void> Function(PdfExportResult result) onShare,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final pageWord = result.pageCount == 1 ? 'page' : 'pages';
      final itemWord = result.itemCount == 1 ? 'record' : 'records';

      return AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.picture_as_pdf_rounded,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            const Expanded(child: Text('PDF Report Ready')),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  result.fileName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${result.pageCount} $pageWord · ${result.itemCount} $itemWord · ${result.fileSizeLabel}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        result.reportTitle,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (result.summaryLines.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final line in result.summaryLines)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              line,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Saved to ${result.filePath}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: result.filePath));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('PDF path copied to clipboard')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy Path'),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await onShare(result);
            },
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: const Text('Share / Open PDF'),
          ),
        ],
      );
    },
  );
}
