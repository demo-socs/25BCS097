import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../models/audio_profile.dart';
import '../services/audio_capture_service.dart';
import '../services/speech_amplifier.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

/// Screen to create, edit, select, save, and delete personalized audio profiles.
class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({
    super.key,
    this.onBack,
    this.onProfileSelected,
    this.profileStore,
    this.captureService = const PlatformAudioCaptureService(),
  });

  final VoidCallback? onBack;
  final ValueChanged<AudioProfile>? onProfileSelected;
  final AudioProfileStore? profileStore;
  final AudioCaptureService captureService;

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  late final AudioProfileStore _store;
  List<AudioProfile> _profiles = const [];
  String? _activeId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _store = widget.profileStore ?? AudioProfileStore();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final profiles = await _store.loadProfiles();
    final activeId = await _store.loadActiveProfileId();
    if (!mounted) return;
    setState(() {
      _profiles = profiles;
      _activeId = activeId;
      _loading = false;
    });
  }

  Future<void> _selectProfile(AudioProfile profile) async {
    await _store.setActiveProfile(profile.id);
    unawaited(
      widget.captureService.updateProcessingParams(
        amplification: profile.amplification,
        noiseReduction: profile.noiseReduction,
        limiterEnabled: profile.limiterEnabled,
        speechFocus: profile.speechFocus,
        mode: profile.mode,
        bassDb: profile.bassDb,
        midDb: profile.midDb,
        trebleDb: profile.trebleDb,
      ),
    );
    widget.onProfileSelected?.call(profile);
    if (!mounted) return;
    setState(() => _activeId = profile.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Active profile: ${profile.name}')),
      );
  }

  Future<void> _openEditor({AudioProfile? existing}) async {
    final saved = await showDialog<AudioProfile>(
      context: context,
      builder: (_) => _AudioProfileEditorDialog(existing: existing),
    );
    if (saved == null) return;

    await _store.saveProfile(saved);
    await _refresh();
    if (_activeId == saved.id || existing == null) {
      await _selectProfile(saved);
    }
  }

  Future<void> _confirmDelete(AudioProfile profile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete profile?'),
        content: Text('Remove "${profile.name}" from your saved audio profiles?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await _store.deleteProfile(profile.id);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              ),
        title: const Text('Audio Profiles'),
        actions: [
          IconButton(
            tooltip: 'New profile',
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: ResponsiveContainer(
                maxWidth: 780,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSectionHeader(
                      title: 'Saved Audio Profiles',
                      subtitle: 'Create, edit, select, and manage your preferred presets',
                      trailing: FilledButton.icon(
                        onPressed: () => _openEditor(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('New'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    for (var i = 0; i < _profiles.length; i++) ...[
                      _ProfileCard(
                        profile: _profiles[i],
                        isActive: _profiles[i].id == _activeId,
                        canDelete: _profiles.length > 1,
                        onSelect: () => _selectProfile(_profiles[i]),
                        onEdit: () => _openEditor(existing: _profiles[i]),
                        onDelete: () => _confirmDelete(_profiles[i]),
                      ),
                      if (i < _profiles.length - 1) const SizedBox(height: AppSpacing.md),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      children: [
                        Icon(Icons.save_outlined, size: 16, color: colors.onSurfaceVariant),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Profiles are saved offline on this device and applied to the audio engine when selected.',
                            style: textTheme.bodySmall,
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

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.isActive,
    required this.canDelete,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final AudioProfile profile;
  final bool isActive;
  final bool canDelete;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final gainDb = SpeechAmplifierDefaults.gainDbFromSlider(profile.amplification);

    return AppSurfaceCard(
      onTap: onSelect,
      borderColor: isActive ? colors.primary : colors.outlineVariant,
      backgroundColor: isActive ? colors.surfaceContainerHighest.withValues(alpha: 0.45) : null,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.name, style: textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${profile.mode} · +${gainDb.toStringAsFixed(1)} dB · ${(profile.noiseReduction * 100).round()}% noise filter',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (isActive)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm + 2,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                  child: Text(
                    'Active',
                    style: textTheme.labelMedium?.copyWith(color: colors.onPrimary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'EQ: Bass ${profile.bassDb.toStringAsFixed(1)} dB · Mid ${profile.midDb.toStringAsFixed(1)} dB · Treble ${profile.trebleDb.toStringAsFixed(1)} dB',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              if (!isActive)
                FilledButton.tonal(
                  onPressed: onSelect,
                  child: const Text('Select'),
                ),
              OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
              ),
              if (canDelete)
                TextButton.icon(
                  onPressed: onDelete,
                  style: TextButton.styleFrom(foregroundColor: colors.error),
                  icon: const Icon(Icons.delete_outline_rounded, size: 16),
                  label: const Text('Delete'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AudioProfileEditorDialog extends StatefulWidget {
  const _AudioProfileEditorDialog({this.existing});

  final AudioProfile? existing;

  @override
  State<_AudioProfileEditorDialog> createState() => _AudioProfileEditorDialogState();
}

class _AudioProfileEditorDialogState extends State<_AudioProfileEditorDialog> {
  static const _modes = ['Conversation', 'Crowd', 'TV', 'Outdoor', 'Quiet', 'Focus'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late String _mode;
  late double _amplification;
  late double _noiseReduction;
  late double _bassDb;
  late double _midDb;
  late double _trebleDb;
  late bool _speechFocus;
  late bool _limiterEnabled;

  @override
  void initState() {
    super.initState();
    final base = widget.existing ??
        AudioProfile(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: '',
        );
    _nameController = TextEditingController(text: base.name);
    _mode = _modes.contains(base.mode) ? base.mode : 'Conversation';
    _amplification = base.amplification;
    _noiseReduction = base.noiseReduction;
    _bassDb = base.bassDb;
    _midDb = base.midDb;
    _trebleDb = base.trebleDb;
    _speechFocus = base.speechFocus;
    _limiterEnabled = base.limiterEnabled;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final profile = AudioProfile(
      id: widget.existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: _nameController.text.trim(),
      mode: _mode,
      amplification: _amplification,
      noiseReduction: _noiseReduction,
      bassDb: _bassDb,
      midDb: _midDb,
      trebleDb: _trebleDb,
      speechFocus: _speechFocus,
      limiterEnabled: _limiterEnabled,
    );
    Navigator.of(context).pop(profile);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final gainDb = SpeechAmplifierDefaults.gainDbFromSlider(_amplification);

    return AlertDialog(
      title: Text(isEditing ? 'Edit profile' : 'New audio profile'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Profile name',
                    hintText: 'e.g. Morning Walk',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a profile name.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _mode,
                  decoration: const InputDecoration(labelText: 'Base mode'),
                  items: [
                    for (final m in _modes) DropdownMenuItem(value: m, child: Text(m)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _mode = v);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Speech gain (+${gainDb.toStringAsFixed(1)} dB)'),
                Slider(
                  value: _amplification,
                  onChanged: (v) => setState(() => _amplification = v),
                ),
                Text('Noise suppression (${(_noiseReduction * 100).round()}%)'),
                Slider(
                  value: _noiseReduction,
                  onChanged: (v) => setState(() => _noiseReduction = v),
                ),
                Text('Bass (${_bassDb.toStringAsFixed(1)} dB)'),
                Slider(
                  value: _bassDb,
                  min: -6,
                  max: 6,
                  divisions: 24,
                  onChanged: (v) => setState(() => _bassDb = v),
                ),
                Text('Midrange (${_midDb.toStringAsFixed(1)} dB)'),
                Slider(
                  value: _midDb,
                  min: -6,
                  max: 6,
                  divisions: 24,
                  onChanged: (v) => setState(() => _midDb = v),
                ),
                Text('Treble (${_trebleDb.toStringAsFixed(1)} dB)'),
                Slider(
                  value: _trebleDb,
                  min: -6,
                  max: 6,
                  divisions: 24,
                  onChanged: (v) => setState(() => _trebleDb = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Speech focus'),
                  value: _speechFocus,
                  onChanged: (v) => setState(() => _speechFocus = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Clipping protection'),
                  value: _limiterEnabled,
                  onChanged: (v) => setState(() => _limiterEnabled = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
