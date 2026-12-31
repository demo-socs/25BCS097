import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

/// Account & Logout screen allowing users to review their session and sign out safely.
class AccountScreen extends StatelessWidget {
  const AccountScreen({
    super.key,
    required this.user,
    required this.onLogout,
    this.showAppBar = true,
  });

  final AuthUser user;
  final VoidCallback onLogout;
  final bool showAppBar;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'H';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out of HearMore?'),
        content: const Text(
          'Your local session will be cleared. You can sign back in at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final body = SingleChildScrollView(
      child: ResponsiveContainer(
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSurfaceCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    child: Text(
                      _initials(user.name),
                      style: textTheme.titleLarge?.copyWith(color: colors.onPrimary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xs),
                        Text(user.email, style: textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const AppSectionHeader(
              title: 'Security',
              subtitle: 'How your credentials are protected on this device',
            ),
            const SizedBox(height: AppSpacing.md),
            const AppFeatureTile(
              icon: Icons.verified_user_outlined,
              title: 'Salted credential storage',
              subtitle: 'Passwords are never saved in plaintext. Each account uses a unique random salt.',
            ),
            const SizedBox(height: AppSpacing.md),
            const AppFeatureTile(
              icon: Icons.shield_outlined,
              title: 'Attempt rate limiting',
              subtitle: 'Repeated failed sign-in attempts trigger a short cooldown automatically.',
            ),
            const SizedBox(height: AppSpacing.xxl),
            OutlinedButton.icon(
              onPressed: () => _confirmLogout(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.error,
                side: BorderSide(color: colors.error.withValues(alpha: 0.5)),
              ),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log out'),
            ),
          ],
        ),
      ),
    );

    if (!showAppBar) return body;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: body,
    );
  }
}
