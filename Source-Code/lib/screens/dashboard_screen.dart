import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onCalculate,
    this.onOpenAccount,
    this.onStartListening,
    this.onOpenScreening,
    this.onOpenModes,
    this.onOpenTvMode,
    this.onOpenCrowdMode,
    this.onOpenAudioProfiles,
    this.onOpenHistory,
    this.onOpenProfile,
    this.onOpenSettings,
    this.userName,
    this.activeMode = 'Conversation',
  });

  final VoidCallback onCalculate;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onStartListening;
  final VoidCallback? onOpenScreening;
  final VoidCallback? onOpenModes;
  final VoidCallback? onOpenTvMode;
  final VoidCallback? onOpenCrowdMode;
  final VoidCallback? onOpenAudioProfiles;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenSettings;
  final String? userName;
  final String activeMode;

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$feature shortcut ready — connect screen next.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final greeting = (userName != null && userName!.trim().isNotEmpty)
        ? 'Welcome back, ${userName!.trim()}'
        : 'Personalized hearing assistance';

    return SafeArea(
      child: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: Icon(Icons.graphic_eq_rounded, color: colors.onPrimary, size: 22),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('HearMore', style: textTheme.headlineSmall),
                        Text(
                          greeting,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    onPressed: onOpenSettings ?? () => _showComingSoon(context, 'Settings'),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                  IconButton(
                    tooltip: 'Profile',
                    onPressed: onOpenProfile ??
                        onOpenAccount ??
                        () => _showComingSoon(context, 'Profile'),
                    icon: const Icon(Icons.account_circle_outlined, size: 28),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppHeroBanner(
                eyebrow: 'Live Audio Assist',
                title: 'Start Listening',
                subtitle:
                    'Boost speech clarity, reduce background noise, and adapt quickly with your $activeMode preset.',
                actionLabel: 'Start Listening',
                actionIcon: Icons.headset_mic_rounded,
                onAction: onStartListening ?? onCalculate,
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Quick Status',
                subtitle: 'Your current listening snapshot',
              ),
              const SizedBox(height: AppSpacing.md),
              AppResponsiveGrid(
                children: [
                  const AppStatCard(
                    icon: Icons.graphic_eq_rounded,
                    label: 'Amplifier',
                    value: 'Ready',
                    caption: 'Tap Start Listening to begin',
                  ),
                  AppStatCard(
                    icon: Icons.tune_rounded,
                    label: 'Active Mode',
                    value: activeMode,
                    caption: 'Balanced for daily speech',
                  ),
                  const AppStatCard(
                    icon: Icons.hearing_rounded,
                    label: 'Screening',
                    value: 'Due',
                    caption: 'Run a quick check anytime',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              const AppSectionHeader(
                title: 'Shortcuts',
                subtitle: 'Jump straight to key HearMore features',
              ),
              const SizedBox(height: AppSpacing.md),
              AppResponsiveGrid(
                maxColumns: 2,
                children: [
                  AppFeatureTile(
                    icon: Icons.hearing_rounded,
                    title: 'Hearing Screening',
                    subtitle: 'Take a quick check to tailor your amplification profile.',
                    onTap: onOpenScreening ?? () => _showComingSoon(context, 'Hearing Screening'),
                  ),
                  AppFeatureTile(
                    icon: Icons.tune_rounded,
                    title: 'Listening Modes',
                    subtitle: 'Switch between Conversation, Outdoor, Quiet, Focus, and TV.',
                    onTap: onOpenModes ?? () => _showComingSoon(context, 'Listening Modes'),
                  ),
                  AppFeatureTile(
                    icon: Icons.tv_rounded,
                    title: 'TV Mode',
                    subtitle: 'Dialogue equalizer, TV profile, and supported input guide.',
                    onTap: onOpenTvMode ?? () => _showComingSoon(context, 'TV Mode'),
                  ),
                  AppFeatureTile(
                    icon: Icons.groups_rounded,
                    title: 'Crowd Mode',
                    subtitle: 'Strong noise suppression and speech focus for busy places.',
                    onTap: onOpenCrowdMode ?? () => _showComingSoon(context, 'Crowd Mode'),
                  ),
                  AppFeatureTile(
                    icon: Icons.bookmarks_outlined,
                    title: 'Audio Profiles',
                    subtitle: 'Create, edit, select, save, and delete your sound presets.',
                    onTap: onOpenAudioProfiles ?? () => _showComingSoon(context, 'Audio Profiles'),
                  ),
                  AppFeatureTile(
                    icon: Icons.history_rounded,
                    title: 'History',
                    subtitle: 'View and delete saved session details and screening summaries.',
                    onTap: onOpenHistory ?? () => _showComingSoon(context, 'History'),
                  ),
                  AppFeatureTile(
                    icon: Icons.person_outline_rounded,
                    title: 'Profile',
                    subtitle: 'View your account details, session security, and log out.',
                    onTap: onOpenProfile ??
                        onOpenAccount ??
                        () => _showComingSoon(context, 'Profile'),
                  ),
                  AppFeatureTile(
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    subtitle: 'Adjust audio preferences, theme, and accessibility options.',
                    onTap: onOpenSettings ?? () => _showComingSoon(context, 'Settings'),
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
