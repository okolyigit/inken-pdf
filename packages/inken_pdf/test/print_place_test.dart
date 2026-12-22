// Özel ölçekle yazdırma (Linux): sayfalar kâğıda gerçek boyutun katı olarak
// yerleşir. Gerçek PDFium ile render edilip piksel karşılaştırılır.
import 'package:flutter_test/flutter_test.dart';
import 'package:inken_core/inken_core.dart';
import 'package:inken_pdf/inken_pdf.dart';

import 'pdfium_test_helper.dart';

/// İki render'ın farklı piksel oranı (renk farkı 40'tan büyükse farklı).
double _diff(Rendered a, Rendered b) {
  expect((a.width, a.height), (b.width, b.height));
  var bad = 0;
  for (var y = 0; y < a.height; y++) {
    for (var x = 0; x < a.width; x++) {
      final p = a.rgb(x, y), q = b.rgb(x, y);
      final d = [16, 8, 0]
          .map((s) => (((p >> s) & 255) - ((q >> s) & 255)).abs())
          .reduce((m, v) => m > v ? m : v);
      if (d > 40) bad++;
    }
  }
  return bad / (a.width * a.height);
}

void main() {
  setUpPdfium();

  test(
    'ölçek 1, kâğıt sayfa boyunda: sayfa aynen (döndürülmüş, kırpılmış)',
    () {
      for (final name in ['two_pages.pdf', 'rotated.pdf']) {
        final src = fixture(name);
        final sizes = pageSizes(src);
        for (var i = 0; i < sizes.length; i++) {
          final one = extractPdfPages(src, [i]);
          final out = placePdfPagesOnPaper(
            one,
            paper: sizes[i],
            scale: 1,
            orientation: PrintOrientation.portrait,
          );
          expect(pageSizes(out).single, sizes[i]);
          expect(
            _diff(render(out, 0), render(src, i)),
            lessThan(0.002),
            reason: '$name sayfa ${i + 1}',
          );
        }
      }
    },
  );

  test('ölçek 0,5: sayfa kâğıdın ortasında, yarı boyda', () {
    final src = fixture('rotated.pdf'); // 400 × 600, sol altta gri kare
    final out = placePdfPagesOnPaper(
      extractPdfPages(src, [0]),
      paper: (width: 400, height: 600),
      scale: 0.5,
    );
    final r = render(out, 0);
    // Kare (20..50, 20..50 PDF; ekranda sol alt) → kâğıtta 100 + 10..25,
    // 150 + 275..290 (y aşağı).
    expect(r.rgb(117, 432), isNot(0xFFFFFF), reason: 'kare yarı boyda');
    expect(r.rgb(30, 570), 0xFFFFFF, reason: 'eski yerinde değil');
    expect(r.rgb(5, 5), 0xFFFFFF);
  });

  test('otomatik yönde yatay sayfa dikey kâğıtta saat yönünde döner', () {
    final src = fixture('rotated.pdf');
    // 2. sayfa /Rotate 90: ekranda 600 × 400 (yatay).
    final out = placePdfPagesOnPaper(
      extractPdfPages(src, [1]),
      paper: (width: 400, height: 600),
      scale: 1,
    );
    final turned = render(out, 0);
    final shown = render(src, 1);
    expect((shown.width, shown.height), (600, 400));
    // Saat yönünde çeyrek tur: ekrandaki (u, v) → kâğıtta (400 - v, u).
    var bad = 0, dark = 0;
    for (var v = 0; v < 400; v += 4) {
      for (var u = 0; u < 600; u += 4) {
        final a = shown.rgb(u, v);
        if (a != 0xFFFFFF) dark++;
        if ((a == 0xFFFFFF) != (turned.rgb(399 - v, u) == 0xFFFFFF)) bad++;
      }
    }
    expect(dark, greaterThan(0));
    expect(bad, lessThan(dark * 0.1 + 2));
  });

  test('ölçek pozitif olmalı', () {
    expect(
      () => placePdfPagesOnPaper(
        fixture('two_pages.pdf'),
        paper: (width: 100, height: 100),
        scale: 0,
      ),
      throwsArgumentError,
    );
  });
}
