import 'package:material_ui/material_ui.dart';

import '../core/responsive.dart';
import '../widgets/app_components.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: const ResponsiveContainer(
        maxWidth: 640,
        child: Center(
          child: AppEmptyState(
            icon: Icons.history_rounded,
            title: 'No saved calculations',
            message: 'Saved estimates will appear here once you complete and store a calculation.',
          ),
        ),
      ),
    );
  }
}
