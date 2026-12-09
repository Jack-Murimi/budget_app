import 'package:flutter/material.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/widgets/motion.dart';

/// Hero card: gradient surface, oversized animated net worth, glass pills.
class SpendingSummaryCard extends StatelessWidget {
  final double netWorth;
  final double totalSpent;
  final double totalIncome;
  final String month;
  final bool hiddenBalances;
  final VoidCallback? onTap;

  const SpendingSummaryCard({
    super.key,
    required this.netWorth,
    required this.totalSpent,
    required this.totalIncome,
    required this.month,
    this.hiddenBalances = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final net = totalIncome - totalSpent;
    final isPositive = net >= 0;
    final onHero = scheme.onPrimaryContainer;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Pressable(
        haptic: true,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.28),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  scheme.primaryContainer,
                  Color.lerp(
                    scheme.primaryContainer,
                    scheme.tertiaryContainer,
                    0.7,
                  )!,
                ],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HeroGridPainter(
                      color: onHero.withValues(alpha: 0.045),
                    ),
                  ),
                ),
                Positioned(
                  right: -40,
                  top: -40,
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: onHero.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            l10n.netWorth,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: onHero.withValues(alpha: 0.78),
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                          if (onTap != null) ...[
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: onHero.withValues(alpha: 0.7),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            month,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: onHero.withValues(alpha: 0.72),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: hiddenBalances
                            ? Text(
                                CurrencyFormatter.formatAmount(
                                  netWorth,
                                  hidden: true,
                                ),
                                style: theme.textTheme.displaySmall?.copyWith(
                                  fontSize: 38,
                                  color: onHero,
                                ),
                              )
                            : AnimatedAmount(
                                value: netWorth,
                                format: CurrencyFormatter.format,
                                style: theme.textTheme.displaySmall?.copyWith(
                                  fontSize: 38,
                                  color: onHero,
                                ),
                              ),
                      ),
                      const SizedBox(height: 10),
                      AnimatedContainer(
                        duration: Motion.medium,
                        curve: Motion.emphasized,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isPositive
                              ? scheme.primary.withValues(alpha: 0.16)
                              : scheme.error.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: (isPositive ? scheme.primary : scheme.error)
                                .withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPositive
                                  ? Icons.trending_up_rounded
                                  : Icons.trending_down_rounded,
                              size: 14,
                              color: isPositive ? scheme.primary : scheme.error,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              hiddenBalances
                                  ? CurrencyFormatter.formatAmount(
                                      net,
                                      hidden: true,
                                    )
                                  : '${isPositive ? '+' : ''}${CurrencyFormatter.format(net)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color:
                                    isPositive ? scheme.primary : scheme.error,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                            if (!hiddenBalances) ...[
                              const SizedBox(width: 4),
                              Text(
                                l10n.thisMonthSuffix,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: (isPositive
                                          ? scheme.primary
                                          : scheme.error)
                                      .withValues(alpha: 0.85),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryPill(
                              icon: Icons.south_west_rounded,
                              label: l10n.income,
                              amount: totalIncome,
                              color: scheme.primary,
                              hiddenBalances: hiddenBalances,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SummaryPill(
                              icon: Icons.north_east_rounded,
                              label: l10n.expensesLabel,
                              amount: totalSpent,
                              color: scheme.error,
                              hiddenBalances: hiddenBalances,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroGridPainter extends CustomPainter {
  final Color color;

  const _HeroGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8;
    const step = 26.0;
    for (double x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_HeroGridPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SummaryPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final double amount;
  final Color color;
  final bool hiddenBalances;

  const _SummaryPill({
    required this.icon,
    required this.label,
    required this.amount,
    required this.color,
    this.hiddenBalances = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: theme.textTheme.labelSmall,
                    overflow: TextOverflow.ellipsis),
                hiddenBalances
                    ? Text(
                        CurrencyFormatter.formatAmount(
                          amount,
                          hidden: true,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : AnimatedAmount(
                        value: amount,
                        format: CurrencyFormatter.formatCompact,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
