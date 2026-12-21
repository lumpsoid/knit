import 'dart:async';

import 'package:flutter/material.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/incoming_share/incoming_shares.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// Wraps the Onboard page: with no identity yet nothing can be signed or
/// opened, so each share from another app (§4.7) and each home-screen widget
/// tap is taken and refused. A share is dropped with a message, and so is a
/// widget being set up; a tap on a set-up widget just lands here.
class OnboardRequestsGate extends StatefulWidget {
  const OnboardRequestsGate({
    super.key,
    required this.shares,
    required this.widgets,
    required this.child,
  });

  final IncomingShares shares;
  final CollectionWidgets widgets;
  final Widget child;

  @override
  State<OnboardRequestsGate> createState() => _OnboardRequestsGateState();
}

class _OnboardRequestsGateState extends State<OnboardRequestsGate> {
  late final StreamSubscription<List<SharedItem>?> _shares;
  late final StreamSubscription<CollectionWidgetRequest?> _widgetRequests;

  @override
  void initState() {
    super.initState();
    _shares = widget.shares.watch().listen((_) => _refuseShare());
    _widgetRequests = widget.widgets.watch().listen(
      (_) => _refuseWidgetRequest(),
    );
  }

  @override
  void dispose() {
    unawaited(_shares.cancel());
    unawaited(_widgetRequests.cancel());
    super.dispose();
  }

  void _refuseShare() {
    if (!mounted || widget.shares.take() == null) return;
    _say(AppLocalizations.of(context).shareCaptureNeedsSetup);
  }

  void _refuseWidgetRequest() {
    if (!mounted) return;
    switch (widget.widgets.take()) {
      case ConfigureWidgetRequest():
        _say(AppLocalizations.of(context).collectionWidgetNeedsSetup);
      case OpenCollectionRequest() || QuickInputRequest() || null:
        break;
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => widget.child;
}
