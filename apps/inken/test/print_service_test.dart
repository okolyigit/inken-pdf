import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inken/platform/print_service.dart';
import 'package:inken_core/inken_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('yazıcıya giden sıra', () {
    PrintRequest request(PrintDuplex duplex) => PrintRequest(
      pages: const [0, 1, 2, 3],
      copies: 2,
      collate: false,
      duplex: duplex,
    );

    test('tek taraflı: sayfa sayfa', () {
      expect(request(PrintDuplex.off).sequence, [0, 0, 1, 1, 2, 2, 3, 3]);
    });

    test('çift taraflı: aynı sayfa kâğıdın iki yüzüne düşmez', () {
      for (final d in [PrintDuplex.longEdge, PrintDuplex.shortEdge]) {
        expect(request(d).sequence, [0, 1, 0, 1, 2, 3, 2, 3]);
      }
    });
  });

  test('tek taraflı Linux işinde kopya ve harmanlama CUPS\'a gider', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('inken/print');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Map<Object?, Object?>? sent;
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent = call.arguments as Map<Object?, Object?>;
      return 'printed';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final dir = Directory.systemTemp.createTempSync('inken-print');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/a.pdf')..writeAsBytesSync([1]);
    await PlatformPrintService().printPdf(
      file.path,
      title: 'a',
      request: const PrintRequest(
        pages: [0, 1],
        pageCount: 2,
        copies: 3,
        collate: false,
      ),
    );
    expect(sent?['path'], file.path);
    expect(sent?['copies'], 3);
    expect(sent?['collate'], false);
  });
}
