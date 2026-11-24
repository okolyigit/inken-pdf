import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inken/features/files/recent_documents.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'küçük resim üretilirken kapanırsa hata yok, resim kaydedilir',
    () async {
      final dir = Directory.systemTemp.createTempSync('inken_recent_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = await RecentStore.load(directory: dir);
      final thumbnail = Completer<Uint8List?>();
      final container = ProviderContainer(
        overrides: [
          recentStoreProvider.overrideWithValue(store),
          thumbnailerProvider.overrideWithValue((_) => thumbnail.future),
        ],
      );
      final notifier = container.read(recentDocumentsProvider.notifier);
      final remembering = notifier.remember(
        location: '/ders/birinci.pdf',
        name: 'birinci.pdf',
        bytes: Uint8List(1),
      );
      expect(container.read(recentDocumentsProvider), hasLength(1));

      // Belge (ve sağlayıcı) kapanır; resim sonra gelir.
      container.dispose();
      thumbnail.complete(Uint8List.fromList([1, 2, 3]));
      await remembering;
      await store.flush();

      expect(store.thumbnailFile('/ders/birinci.pdf')!.readAsBytesSync(), [
        1,
        2,
        3,
      ]);
    },
  );
}
