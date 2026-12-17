import 'dart:async';

import 'package:knit/core/attachments/domain/image_picker_port.dart';
import 'package:knit/core/attachments/domain/picked_image.dart';

/// [ImagePickerPort] that hands back [next] (null: the user cancelled), or
/// waits on [hold] when one is set, so a test can act while a pick runs.
final class FakeImagePicker implements ImagePickerPort {
  PickedImage? next;
  Completer<PickedImage?>? hold;
  int pickCalls = 0;

  @override
  Future<PickedImage?> pickImage({
    ImagePickerSource source = ImagePickerSource.gallery,
  }) {
    pickCalls++;
    return hold?.future ?? Future.value(next);
  }

  @override
  Future<List<PickedImage>> pickImages() async {
    pickCalls++;
    return [?next];
  }
}
