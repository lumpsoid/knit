import 'dart:async';

import 'package:flutter/material.dart';
import 'package:knit/app/incoming/incoming_share_plan.dart';
import 'package:knit/features/collection/presentation/collection_page.dart';
import 'package:knit/features/collection/presentation/collection_route_args.dart';
import 'package:knit/features/collection_share/presentation/collection_share_import_sheet.dart';
import 'package:knit/features/collection_share/presentation/collection_share_scope.dart';
import 'package:knit/features/collection_widget/collection_widget_picker_page.dart';
import 'package:knit/features/collection_widget/collection_widget_targets_repository.dart';
import 'package:knit/features/share_capture/share_capture_outcomes.dart';
import 'package:knit/features/share_capture/share_capture_page.dart';
import 'package:knit/features/share_capture/share_capture_repository.dart';
import 'package:knit/features/timeline/domain/timeline_channel.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/collection_widgets/collection_widgets.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_request.dart';
import 'package:knit/shared/collection_widgets/models/collection_widget_tap.dart';
import 'package:knit/shared/incoming_share/incoming_shares.dart';
import 'package:knit/shared/incoming_share/models/shared_item.dart';

/// Wraps the Timeline page and hands each request from outside the app to the
/// feature that takes it: a home-screen widget tap opens its collection (or
/// the widget picker), a share from another app opens the capture screen, or
/// the collection import for a `.knitc` file (§4.7).
///
/// Composition, like `router.dart`: it is the one place those features meet.
/// What a request leads to is decided by [CollectionWidgets.resolve] and
/// [IncomingSharePlan]; this view only shows it, one request at a time.
///
/// While mounted it keeps the widgets' tiles current: the Timeline is only
/// shown once the store is up and an identity exists.
class TimelineRequestsGate extends StatefulWidget {
  const TimelineRequestsGate({
    super.key,
    required this.shares,
    required this.widgets,
    required this.shareCapture,
    required this.widgetTargets,
    required this.collectionRouteArgs,
    required this.timeline,
    required this.child,
  });

  final IncomingShares shares;
  final CollectionWidgets widgets;
  final ShareCaptureRepository shareCapture;
  final CollectionWidgetTargetsRepository widgetTargets;

  /// The Collection page's carrier, until that page has a route (vc-arch 18).
  final CollectionRouteArgsWriter collectionRouteArgs;

  /// Told to re-read the home feed after a capture, until the Timeline
  /// migrates (vc-arch 15).
  final TimelineChannelEmitter timeline;

  final Widget child;

  @override
  State<TimelineRequestsGate> createState() => _TimelineRequestsGateState();
}

class _TimelineRequestsGateState extends State<TimelineRequestsGate> {
  late final StreamSubscription<List<SharedItem>?> _shares;
  late final StreamSubscription<CollectionWidgetRequest?> _widgetRequests;
  late final TileKeeping _tiles;

  /// Leaving the app is when the home screen becomes visible: redraw then.
  late final AppLifecycleListener _lifecycle;

  /// A request is on screen: the next one waits until it is done, so pages
  /// never stack.
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    _shares = widget.shares.watch().listen((_) => _showNext());
    _widgetRequests = widget.widgets.watch().listen((_) => _showNext());
    _tiles = widget.widgets.keepTilesCurrent();
    _lifecycle = AppLifecycleListener(onHide: _tiles.refresh);
  }

  @override
  void dispose() {
    unawaited(_shares.cancel());
    unawaited(_widgetRequests.cancel());
    _tiles.stop();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _showNext() async {
    if (_showing) return;
    _showing = true;
    while (mounted) {
      if (widget.widgets.take() case final request?) {
        await _showWidgetTap(request);
      } else if (widget.shares.take() case final items?) {
        await _showShare(items);
      } else {
        break;
      }
    }
    _showing = false;
  }

  Future<void> _showWidgetTap(CollectionWidgetRequest request) async {
    final tap = await widget.widgets.resolve(request);
    if (!mounted) return;
    final navigator = Navigator.of(context);
    // A widget tap starts over from the Timeline: whatever the user left open
    // the last time is dropped, so repeated taps never stack pages.
    final home = ModalRoute.of(context);
    bool isHome(Route<dynamic> route) =>
        home == null ? route.isFirst : route == home;
    switch (tap) {
      case OpenBoundCollection(:final collectionId, :final quickInput):
        widget.collectionRouteArgs.open(collectionId, quickInput: quickInput);
        // Not awaited: a later tap must not wait for this page to close.
        unawaited(
          navigator.pushAndRemoveUntil(CollectionPage.route(), isHome).then((
            sent,
          ) async {
            // Quick input sent → back to the home screen; backing out stays.
            if (quickInput && (sent ?? false)) {
              await widget.widgets.returnToHomeScreen();
            }
          }),
        );
      case BoundCollectionRemoved():
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).collectionWidgetRemoved),
          ),
        );
      case ChooseWidgetCollection(:final widgetId):
        await navigator.pushAndRemoveUntil(
          CollectionWidgetPickerPage.route(
            widgetId: widgetId,
            targets: widget.widgetTargets,
            widgets: widget.widgets,
          ),
          isHome,
        );
        // Picked or dismissed, the setup started on the home screen.
        await widget.widgets.returnToHomeScreen();
    }
  }

  Future<void> _showShare(List<SharedItem> items) async {
    switch (IncomingSharePlan.of(
      items,
      canImport: CollectionShareScope.canImport,
    )) {
      case ImportCollectionFile(:final path):
        final controller = CollectionShareScope.createImport();
        unawaited(controller.open(path));
        await CollectionShareImportSheet.showAndOpen(context, controller);
      case CaptureSharedItems(:final items):
        final navigator = Navigator.of(context);
        final saved = await navigator.push(
          ShareCapturePage.route(items: items, repository: widget.shareCapture),
        );
        // Even a failed save may have written some cards.
        widget.timeline.emit(const RefreshChannelEvent());
        if (saved != null && mounted) _confirm(navigator, saved);
    }
  }

  void _confirm(NavigatorState navigator, SharedItemsSaved saved) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.shareCaptureSaved(saved.cardCount, saved.title)),
        action: SnackBarAction(
          label: l10n.actionOpen,
          onPressed: () {
            widget.collectionRouteArgs.open(saved.collectionId);
            unawaited(navigator.push(CollectionPage.route()));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
