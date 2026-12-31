import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../services/local_history_store.dart';
import '../theme/app_theme.dart';
import '../widgets/app_components.dart';

/// Displays locally saved listening session metadata and screening summaries.
/// Conversations and raw audio are never stored.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    this.onBack,
    this.historyStore,
  });

  final VoidCallback? onBack;
  final LocalHistoryStore? historyStore;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late final LocalHistoryStore _store;
  List<ListeningSessionRecord> _sessions = const [];
  List<ScreeningHistoryRecord> _screenings = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _store = widget.historyStore ?? LocalHistoryStore();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final sessions = await _store.loadSessions();
    final screenings = await _store.loadScreenings();
    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _screenings = screenings;
      _loading = false;
    });
  }

  Future<void> _deleteSession(String id) async {
    await _store.deleteSession(id);
    await _refresh();
  }

  Future<void> _deleteScreening(String id) async {
    await _store.deleteScreening(id);
    await _refresh();
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear all history?'),
        content: const Text(
          'This permanently deletes all saved listening session details and screening summaries from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Clear all'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _store.clearAll();
    await _refresh();
  }

  String _formatDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d $h:$min';
  }

  String _formatDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final mins = seconds ~/ 60;
    final rem = seconds % 60;
    return '${mins}m ${rem}s';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final hasAny = _sessions.isNotEmpty || _screenings.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              ),
        title: const Text('History'),
        actions: [
          if (hasAny)
            TextButton.icon(
              onPressed: _confirmClearAll,
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Clear all'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: ResponsiveContainer(
                maxWidth: 760,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.verified_user_outlined, size: 16, color: colors.onSurfaceVariant),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Metadata only. Conversations and audio are never saved.',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    if (!hasAny)
                      const AppEmptyState(
                        icon: Icons.history_rounded,
                        title: 'No saved history',
                        message:
                            'Completed listening sessions and screening summaries will appear here.',
                      )
                    else ...[
                      if (_sessions.isNotEmpty) ...[
                        const AppSectionHeader(
                          title: 'Listening Sessions',
                          subtitle: 'Saved mode, duration, and processing levels',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        for (final session in _sessions) ...[
                          AppFeatureTile(
                            icon: Icons.headset_mic_outlined,
                            title: '${session.mode} · ${_formatDuration(session.durationSeconds)}',
                            subtitle:
                                'Gain ${(session.amplification * 100).round()}% · '
                                'Noise ${(session.noiseReduction * 100).round()}% · '
                                '${_formatDate(session.timestamp)}',
                            trailing: IconButton(
                              tooltip: 'Delete session',
                              icon: Icon(Icons.delete_outline_rounded, color: colors.error),
                              onPressed: () => _deleteSession(session.id),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      if (_screenings.isNotEmpty) ...[
                        const AppSectionHeader(
                          title: 'Screening Summaries',
                          subtitle: 'Preliminary uncalibrated checks (not a diagnosis)',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        for (final item in _screenings) ...[
                          AppFeatureTile(
                            icon: Icons.hearing_rounded,
                            title: 'Heard ${item.heardCount} of ${item.totalPrompts} prompts',
                            subtitle:
                                'Left: ${item.leftEarHeard}/4 · Right: ${item.rightEarHeard}/4 · '
                                'Avg ${item.averageResponseTimeMs} ms · '
                                '${_formatDate(item.timestamp)}',
                            trailing: IconButton(
                              tooltip: 'Delete screening',
                              icon: Icon(Icons.delete_outline_rounded, color: colors.error),
                              onPressed: () => _deleteScreening(item.id),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],
                      ],
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}
