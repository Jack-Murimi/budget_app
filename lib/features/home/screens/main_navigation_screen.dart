import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../../l10n/l10n.dart';
import '../../../shared/widgets/motion.dart';
import '../../budgets/screens/budgets_screen.dart';
import '../../budgets/widgets/breeze_budget_widgets.dart';
import '../../more/screens/more_screen.dart';
import '../../transactions/screens/transactions_screen.dart';
import '../providers/navigation_providers.dart';
import '../widgets/floating_action_buttons.dart';
import 'home_screen.dart';

class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() =>
      _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen> {
  final Set<int> _mountedTabs = {};

  static const _pages = <Widget>[
    HomeScreen(),
    TransactionsScreen(isEmbedded: true),
    BudgetsScreen(),
    MoreScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = BreezePalette.of(context);
    final selectedIndex = ref.watch(selectedTabProvider);
    final clampedIndex = selectedIndex.clamp(0, 3);
    final showFab = clampedIndex == 0 || clampedIndex == 1;
    _mountedTabs.add(clampedIndex);

    return Scaffold(
      body: IndexedStack(
        index: clampedIndex,
        children: [
          for (var i = 0; i < _pages.length; i++)
            _mountedTabs.contains(i)
                ? _TabFade(active: i == clampedIndex, child: _pages[i])
                : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _BreezeBottomNavBar(
        selectedIndex: clampedIndex,
        palette: p,
        onSelected: (i) {
          if (i != clampedIndex) HapticFeedback.selectionClick();
          ref.read(selectedTabProvider.notifier).state = i;
        },
        items: [
          _BreezeNavItem(
            icon: PhosphorIconsRegular.house,
            activeIcon: PhosphorIconsFill.house,
            label: l10n.navHome,
          ),
          _BreezeNavItem(
            icon: PhosphorIconsRegular.receipt,
            activeIcon: PhosphorIconsFill.receipt,
            label: l10n.navTransactions,
          ),
          _BreezeNavItem(
            icon: PhosphorIconsRegular.chartPieSlice,
            activeIcon: PhosphorIconsFill.chartPieSlice,
            label: l10n.navBudgets,
          ),
          _BreezeNavItem(
            icon: PhosphorIconsRegular.dotsThreeCircle,
            activeIcon: PhosphorIconsFill.dotsThreeCircle,
            label: l10n.navMore,
          ),
        ],
      ),
      floatingActionButton: AnimatedSwitcher(
        duration: Motion.medium,
        switchInCurve: Motion.emphasizedDecelerate,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: anim,
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: showFab
            ? const HomeFloatingActionButtons(key: ValueKey('fabs'))
            : const SizedBox.shrink(key: ValueKey('no-fab')),
      ),
    );
  }
}

class _BreezeNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _BreezeNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}

/// Flat, pill-less bottom navigation bar matching the Stitch Breeze design.
class _BreezeBottomNavBar extends StatelessWidget {
  final int selectedIndex;
  final BreezePalette palette;
  final ValueChanged<int> onSelected;
  final List<_BreezeNavItem> items;

  const _BreezeBottomNavBar({
    required this.selectedIndex,
    required this.palette,
    required this.onSelected,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final theme = Theme.of(context);
    return Material(
      color: p.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.line, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => onSelected(i),
                      splashColor: p.primary.withValues(alpha: 0.08),
                      highlightColor: Colors.transparent,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            i == selectedIndex
                                ? items[i].activeIcon
                                : items[i].icon,
                            size: 22,
                            color: i == selectedIndex ? p.primary : p.ink2,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            items[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 11,
                              fontWeight: i == selectedIndex
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: i == selectedIndex ? p.primary : p.ink2,
                            ),
                          ),
                        ],
                      ),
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

/// Fade-through + subtle rise whenever a tab becomes active.
class _TabFade extends StatelessWidget {
  final bool active;
  final Widget child;
  const _TabFade({required this.active, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: active ? 1 : 0,
      duration: active ? Motion.medium : Duration.zero,
      curve: Motion.emphasizedDecelerate,
      child: AnimatedSlide(
        offset: active ? Offset.zero : const Offset(0, 0.015),
        duration: active ? Motion.medium : Duration.zero,
        curve: Motion.emphasizedDecelerate,
        child: child,
      ),
    );
  }
}
