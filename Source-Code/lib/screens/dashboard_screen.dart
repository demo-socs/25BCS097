import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onCalculate,
    this.onOpenAccount,
  });

  final VoidCallback onCalculate;
  final VoidCallback? onOpenAccount;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('RainWater', style: textTheme.headlineMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Collection planner',
                          style: textTheme.bodyLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onOpenAccount != null)
                    IconButton(
                      tooltip: 'Account & Logout',
                      onPressed: onOpenAccount,
                      icon: const Icon(Icons.account_circle_outlined, size: 28),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppHeroBanner(
                eyebrow: 'Ready to plan',
                title: 'Estimate your rainwater potential',
                subtitle: 'Calculate roof runoff, plan storage capacity, and review saved estimates with a clear layout on any screen size.',
                actionLabel: 'Start calculation',
                actionIcon: Icons.calculate_rounded,
                onAction: onCalculate,
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Overview',
                subtitle: 'Reusable design tokens and responsive metrics',
              ),
              const SizedBox(height: AppSpacing.md),
              const AppResponsiveGrid(
                children: [
                  AppStatCard(
                    icon: Icons.water_drop_outlined,
                    label: 'Collection',
                    value: 'Ready',
                    caption: 'Run an estimate to populate',
                  ),
                  AppStatCard(
                    icon: Icons.savings_outlined,
                    label: 'Storage',
                    value: '—',
                    caption: 'Suggested tank sizing',
                  ),
                  AppStatCard(
                    icon: Icons.history_rounded,
                    label: 'Saved Logs',
                    value: '0',
                    caption: 'Offline-first history',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Quick actions',
                subtitle: 'Explore the planner tools',
              ),
              const SizedBox(height: AppSpacing.md),
              AppResponsiveGrid(
                maxColumns: 2,
                children: [
                  AppFeatureTile(
                    icon: Icons.calculate_outlined,
                    title: 'Open calculator',
                    subtitle: 'Estimate harvestable volume from roof area and rainfall.',
                    onTap: onCalculate,
                  ),
                  const AppFeatureTile(
                    icon: Icons.menu_book_outlined,
                    title: 'Water guide',
                    subtitle: 'Practical filtration, storage, and maintenance tips.',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
