import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/utils/currency_formatter.dart';
import '../../../shared/widgets/motion.dart';
import '../../budgets/widgets/breeze_budget_widgets.dart';

/// Breeze-styled net worth hero card with crisp surface layering, subtle
/// emerald glow, tabular figures, and inset Income / Expenses stat pills.
class SpendingSummaryCard extends StatelessWidget {
  final double netWorth;
  final double totalSpent;
  final double totalIncome;
  final String month;
  final bool hiddenBalances;
  final VoidCallback? onToggleDiscreet;
  final VoidCallback? onTap;

  const SpendingSummaryCard({
    super.key,
    required this.netWorth,
    required this.totalSpent,
    required this.totalIncome,
    required this.month,
    this.hiddenBalances = false,
    this.onToggleDiscreet,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = BreezePalette.of(context);
    final l10n = context.l10n;
    final net = totalIncome - totalSpent;
    final isPositive = net >= 0;
    final trendColor = isPositive ? p.success : p.danger;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Pressable(
        haptic: true,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: p.surface,
              border: Border.all(
                color: p.isDark
                    ? p.line
                    : p.primary.withValues(alpha: 0.22),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: p.isDark
                    ? [
                        Color.lerp(p.surface, p.primarySoft, 0.55)!,
                        p.surface,
                      ]
                    : [
                        p.primary.withValues(alpha: 0.08),
                        p.surface,
                      ],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -46,
                  top: -46,
                  child: Container(
                    width: 156,
                    height: 156,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.primary.withValues(alpha: p.isDark ? 0.1 : 0.08),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            l10n.netWorth,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: p.ink2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (onTap != null) ...[
                            const SizedBox(width: 4),
                            Icon(
                              PhosphorIconsRegular.caretRight,
                              size: 14,
                              color: p.ink2,
                            ),
                          ],
                          if (onToggleDiscreet != null) ...[
                            const SizedBox(width: 6),
                            Semantics(
                              button: true,
                              label: hiddenBalances
                                  ? l10n.discreetModeShowTooltip
                                  : l10n.discreetModeHideTooltip,
                              child: InkWell(
                                onTap: onToggleDiscreet,
                                borderRadius: BorderRadius.circular(999),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    hiddenBalances
                                        ? PhosphorIconsRegular.eyeSlash
                                        : PhosphorIconsRegular.eye,
                                    size: 16,
                                    color: p.ink2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.surface2,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: p.line),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: p.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  month,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: p.ink2,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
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
                                  fontSize: 34,
                                  color: p.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              )
                            : AnimatedAmount(
                                value: netWorth,
                                format: CurrencyFormatter.format,
                                style: theme.textTheme.displaySmall?.copyWith(
                                  fontSize: 34,
                                  color: p.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isPositive
                              ? p.primarySoft
                              : p.danger.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPositive
                                  ? PhosphorIconsBold.trendUp
                                  : PhosphorIconsBold.trendDown,
                              size: 13,
                              color: trendColor,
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
                                color: trendColor,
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
                                  color: trendColor.withValues(alpha: 0.85),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryPill(
                              icon: PhosphorIconsBold.arrowDownLeft,
                              label: l10n.income,
                              amount: totalIncome,
                              color: p.success,
                              hiddenBalances: hiddenBalances,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SummaryPill(
                              icon: PhosphorIconsBold.arrowUpRight,
                              label: l10n.expensesLabel,
                              amount: totalSpent,
                              color: p.danger,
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
    final p = BreezePalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: p.surface2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(color: p.ink2),
                  overflow: TextOverflow.ellipsis,
                ),
                hiddenBalances
                    ? Text(
                        CurrencyFormatter.formatAmount(
                          amount,
                          hidden: true,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    : AnimatedAmount(
                        value: amount,
                        format: CurrencyFormatter.formatCompact,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: p.ink,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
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
