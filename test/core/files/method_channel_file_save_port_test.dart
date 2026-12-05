import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knit/core/files/files.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(MethodChannelFileSavePort.channelName);
  const file = OutgoingFile(
    path: '/scratch/export.knitc',
    fileName: 'Trips.knitc',
    mimeType: 'application/octet-stream',
    extension: 'knitc',
  );
  final calls = <MethodCall>[];

  void answer(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return handler(call);
        });
  }

  setUp(calls.clear);

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('saves through the channel with the file path, name and mime', () async {
    answer((_) async => true);
    final result = await MethodChannelFileSavePort().save(file);
    expect(result.getOrThrow(), isTrue);
    expect(calls.single.method, 'save');
    expect(calls.single.arguments, {
      'path': '/scratch/export.knitc',
      'fileName': 'Trips.knitc',
      'mimeType': 'application/octet-stream',
    });
  });

  test('a cancelled dialog is not saved', () async {
    answer((_) async => false);
    final result = await MethodChannelFileSavePort().save(file);
    expect(result.getOrThrow(), isFalse);
  });

  test('a platform error is a FileSaveFailure', () async {
    answer((_) async {
      throw PlatformException(code: 'copy_failed');
    });
    final result = await MethodChannelFileSavePort().save(file);
    expect(result.error, isA<FileSaveFailure>());
  });
}
