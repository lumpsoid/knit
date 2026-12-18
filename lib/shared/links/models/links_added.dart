import 'package:flutter/foundation.dart';

/// What a batched link write did (§6.4): the target linked to (a collection
/// made on the fly gets its new id here) and how many links it wrote — pairs
/// already linked are skipped, so it can be fewer than asked, even zero.
@immutable
class LinksAdded {
  const LinksAdded({required this.targetId, required this.count});

  final String targetId;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is LinksAdded && other.targetId == targetId && other.count == count;

  @override
  int get hashCode => Object.hash(targetId, count);
}
