import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import 'crash_reports.dart';

/// Profile: turn crash reports on or off. Hidden in builds that never send them.
class CrashReportsSwitch extends ConsumerStatefulWidget {
  const CrashReportsSwitch({super.key});

  @override
  ConsumerState<CrashReportsSwitch> createState() => _CrashReportsSwitchState();
}

class _CrashReportsSwitchState extends ConsumerState<CrashReportsSwitch> {
  late bool _on = ref.read(crashReporterProvider).enabled;

  Future<void> _set(bool on) async {
    final reporter = ref.read(crashReporterProvider);
    setState(() => _on = on);
    await reporter.setEnabled(on);
    if (mounted) setState(() => _on = reporter.enabled);
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(crashReporterProvider).available) return const SizedBox.shrink();
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: SwitchListTile(
        key: const Key('crash-reports-switch'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.crashReportsTitle),
        subtitle: Text(l10n.crashReportsNote),
        value: _on,
        onChanged: _set,
      ),
    );
  }
}
