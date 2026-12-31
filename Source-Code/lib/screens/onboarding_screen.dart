import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.icon,
    required this.badge,
    required this.title,
    required this.description,
    required this.highlights,
  });

  final IconData icon;
  final String badge;
  final String title;
  final String description;
  final List<String> highlights;
}

/// Three-page HearMore onboarding introducing amplification, noise reduction,
/// and tailored listening modes.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onComplete,
  });

  final VoidCallback onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  static const List<_OnboardingPageData> _pages = [
    _OnboardingPageData(
      icon: Icons.volume_up_rounded,
      badge: '01 · Amplification',
      title: 'Hear voices with clarity',
      description:
          'Smart sound amplification gently boosts speech and subtle cues while keeping sudden loud noises comfortable for your ears.',
      highlights: ['Balanced boost', 'Speech focus', 'Safe ceiling'],
    ),
    _OnboardingPageData(
      icon: Icons.noise_control_off_rounded,
      badge: '02 · Noise Reduction',
      title: 'Quiet the background noise',
      description:
          'Reduce steady hums, fans, street traffic, and crowd chatter so conversations stand out effortlessly in busy places.',
      highlights: ['Adaptive filter', 'Less fatigue', 'Crisper dialogue'],
    ),
    _OnboardingPageData(
      icon: Icons.tune_rounded,
      badge: '03 · Listening Modes',
      title: 'Presets for every moment',
      description:
          'Switch between tailored listening modes designed for quiet rooms, face-to-face talks, outdoor walks, and deep focus.',
      highlights: ['Conversation', 'Outdoor', 'Quiet', 'Focus'],
    ),
  ];

  bool get _isLastPage => _currentPage == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_isLastPage) {
      widget.onComplete();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _previousPage() {
    if (_currentPage == 0) return;
    _controller.previousPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveContainer(
          maxWidth: 680,
          verticalPadding: AppSpacing.lg,
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: colors.onPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text('HearMore', style: textTheme.titleLarge),
                  const Spacer(),
                  if (!_isLastPage)
                    TextButton(
                      onPressed: widget.onComplete,
                      child: const Text('Skip'),
                    ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (index) => setState(() => _currentPage = index),
                  itemBuilder: (context, index) => _OnboardingPageView(page: _pages[index]),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                      height: 8,
                      width: i == _currentPage ? 26 : 8,
                      decoration: BoxDecoration(
                        color: i == _currentPage ? colors.primary : colors.outlineVariant,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  if (_currentPage > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _previousPage,
                        child: const Text('Back'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _nextPage,
                      icon: Icon(
                        _isLastPage ? Icons.check_rounded : Icons.arrow_forward_rounded,
                        size: 20,
                      ),
                      label: Text(_isLastPage ? 'Get started' : 'Next'),
                    ),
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

class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({required this.page});

  final _OnboardingPageData page;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: AppSurfaceCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.xxxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs + 1,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  page.badge,
                  style: textTheme.labelMedium?.copyWith(color: colors.primary),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.primaryBlue, AppColors.accentBlue],
                  ),
                  borderRadius: BorderRadius.circular(AppRadii.xl),
                ),
                child: Icon(page.icon, size: 54, color: AppColors.pureWhite),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(
                page.title,
                style: textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                page.description,
                style: textTheme.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                alignment: WrapAlignment.center,
                children: [
                  for (final label in page.highlights)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs + 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: Text(
                        label,
                        style: textTheme.labelMedium?.copyWith(color: colors.onSurface),
                      ),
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
