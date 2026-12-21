import 'package:knit/features/collection_present/present_screen_port.dart';

/// [PresentScreenPort] that records its calls: `enter` and `leave`.
final class FakePresentScreen implements PresentScreenPort {
  final List<String> calls = [];

  @override
  Future<void> enter() async => calls.add('enter');

  @override
  Future<void> leave() async => calls.add('leave');
}
