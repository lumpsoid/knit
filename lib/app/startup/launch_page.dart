import 'dart:async';

import 'package:flutter/material.dart';
import 'package:knit/app/startup/app_startup.dart';
import 'package:knit/app/startup/startup_state.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The splash at `/`: starts [startup] and shows it running, or failed with
/// Retry. The router leaves it for the first page once [startup] is ready.
final class LaunchPage extends StatefulWidget {
  const LaunchPage({super.key, required this.startup});

  final AppStartup startup;

  @override
  State<LaunchPage> createState() => _LaunchPageState();
}

final class _LaunchPageState extends State<LaunchPage> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.startup.start());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ListenableBuilder(
          listenable: widget.startup,
          builder: (context, _) => switch (widget.startup.state) {
            StartupFailed() => _Failed(
              onRetry: () => unawaited(widget.startup.start()),
            ),
            StartupRunning() || StartupReady() => const _Starting(),
          },
        ),
      ),
    );
  }
}

final class _Starting extends StatelessWidget {
  const _Starting();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          AppLocalizations.of(context).appTitle,
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 24),
        const SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ],
    );
  }
}

final class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
          const SizedBox(height: 16),
          Text(l10n.appLaunchError, style: theme.textTheme.titleMedium),
          const SizedBox(height: 24),
          FilledButton(onPressed: onRetry, child: Text(l10n.actionRetry)),
        ],
      ),
    );
  }
}
