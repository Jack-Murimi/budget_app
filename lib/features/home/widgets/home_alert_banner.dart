import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../shared/widgets/motion.dart';

/// Shared alert/nudge banner used on [HomeScreen] so all urgent items
/// share one consistent visual treatment.
class HomeAlertBanner extends StatelessWidget {
  const HomeAlertBanner({
    super.key,
    required this.icon,
    this.title,
    required this.message,
    required this.isAlert,
    required this.onTap,
    this.extraCount = 0,
    this.onExpandExtras,
    this.onDismiss,
    this.dismissTooltip,
  });

  final IconData icon;
  final String? title;
  final String message;
  final bool isAlert;
  final VoidCallback onTap;
  final int extraCount;
  final VoidCallback? onExpandExtras;
  final VoidCallback? onDismiss;
  final String? dismissTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final accent =
        isAlert ? theme.colorScheme.error : theme.colorScheme.tertiary;
    final bg = isAlert
        ? theme.colorScheme.errorContainer.withValues(alpha: 0.7)
        : theme.colorScheme.tertiaryContainer.withValues(alpha: 0.7);
    final fg = isAlert
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onTertiaryContainer;
    final trailingColor = isAlert ? theme.colorScheme.error : fg;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Pressable(
        haptic: true,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accent.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: trailingColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null)
                      Text(
                        title!,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    Text(
                      message,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight:
                            title != null ? FontWeight.w400 : FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ],
                ),
              ),
              if (onDismiss != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: dismissTooltip,
                  icon: Icon(Icons.close_rounded, size: 18, color: fg),
                  onPressed: onDismiss,
                ),
              if (extraCount > 0 && onExpandExtras != null) ...[
                GestureDetector(
                  onTap: onExpandExtras,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '+$extraCount',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: trailingColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              Text(
                l10n.view,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: trailingColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: trailingColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
