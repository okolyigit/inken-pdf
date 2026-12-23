import 'package:inken_core/inken_core.dart';
import 'package:test/test.dart';

void main() {
  group('sayfa aralığı', () {
    test('tek, aralık, karışık; boşluk ve en tire', () {
      expect(parsePageRanges('2', 5), [1]);
      expect(parsePageRanges('1-3, 5', 5), [0, 1, 2, 4]);
      expect(parsePageRanges(' 2 – 4 ;1', 5), [1, 2, 3, 0]);
      expect(parsePageRanges('3-1', 5), [2, 1, 0], reason: 'geriye doğru');
    });

    test('geçersiz ya da sınır dışı: null', () {
      expect(parsePageRanges('', 5), isNull);
      expect(parsePageRanges('0', 5), isNull);
      expect(parsePageRanges('6', 5), isNull);
      expect(parsePageRanges('1-', 5), isNull);
      expect(parsePageRanges('a', 5), isNull);
      expect(parsePageRanges('1-9', 5), isNull);
    });
  });

  group('yazdırma sırası', () {
    test('kopya, harmanlama, ters', () {
      expect(printSequence([0, 1, 2]), [0, 1, 2]);
      expect(printSequence([0, 1], copies: 2), [0, 1, 0, 1]);
      expect(printSequence([0, 1], copies: 2, collate: false), [0, 0, 1, 1]);
      expect(printSequence([0, 1, 2], reverse: true), [2, 1, 0]);
      expect(printSequence([0, 1], copies: 0), [0, 1]);
    });
  });

  group('tek / çift sayfalar', () {
    test('seçimdeki sıraya göre', () {
      expect(pickSides([0, 1, 2, 3, 4], PrintSides.all), [0, 1, 2, 3, 4]);
      expect(pickSides([0, 1, 2, 3, 4], PrintSides.odd), [0, 2, 4]);
      expect(pickSides([0, 1, 2, 3, 4], PrintSides.even), [1, 3]);
      // Aralık 2–7 (0'dan 1..6): tek 2, 4, 6 → 1, 3, 5.
      expect(pickSides([1, 2, 3, 4, 5, 6], PrintSides.odd), [1, 3, 5]);
      expect(pickSides([1, 2, 3, 4, 5, 6], PrintSides.even), [2, 4, 6]);
      expect(pickSides([7], PrintSides.even), isEmpty);
      expect(pickSides(const [], PrintSides.odd), isEmpty);
    });
  });

  group('çift taraflı sıra', () {
    test('harmanlanmayan kopyalar kâğıt kâğıt: 6 sayfa, 4 kopya', () {
      expect(duplexSequence([0, 1, 2, 3, 4, 5], copies: 4, collate: false), [
        for (final front in [0, 2, 4])
          for (var c = 0; c < 4; c++) ...[front, front + 1],
      ]);
    });

    test('harmanlanan kopyalar takım takım', () {
      expect(duplexSequence([0, 1, 2, 3], copies: 2), [
        0, 1, 2, 3, 0, 1, 2, 3, //
      ]);
    });

    test('tek sayıda sayfa: sonraki kopya yeni kâğıttan başlar', () {
      expect(duplexSequence([0, 1, 2]), [0, 1, 2]);
      expect(duplexSequence([0, 1, 2], copies: 2), [
        0, 1, 2, blankPage, 0, 1, 2, //
      ]);
      expect(duplexSequence([4], copies: 3), [4, blankPage, 4, blankPage, 4]);
    });

    test('ters sıra kâğıtları çevirir, ön ve arka yüzü değil', () {
      expect(duplexSequence([0, 1, 2], reverse: true), [2, blankPage, 0, 1]);
      expect(duplexSequence(const []), isEmpty);
    });
  });

  group('elle çift taraflı', () {
    test('çift sayıda sayfa: ön ve arka yüzler eşleşir', () {
      final p = manualDuplexPasses([0, 1, 2, 3]);
      expect(p.fronts, [0, 2]);
      expect(p.backs, [1, 3]);
    });

    test('tek sayıda sayfa: son kâğıdın arkası boş', () {
      final p = manualDuplexPasses([0, 1, 2, 3, 4]);
      expect(p.fronts, [0, 2, 4]);
      expect(p.backs, [1, 3, blankPage]);
    });

    test('arka yüzler ters sırada; boş sayfa yine son kâğıdın', () {
      final p = manualDuplexPasses([0, 1, 2, 3, 4], reverseBacks: true);
      expect(p.fronts, [0, 2, 4]);
      expect(p.backs, [blankPage, 3, 1]);
    });

    test('kopyalar iki geçişte aynı düzende', () {
      final c = manualDuplexPasses([0, 1, 2], copies: 2);
      expect(c.fronts, [0, 2, 0, 2]);
      expect(c.backs, [1, blankPage, 1, blankPage]);
      final n = manualDuplexPasses([0, 1, 2], copies: 2, collate: false);
      expect(n.fronts, [0, 0, 2, 2]);
      expect(n.backs, [1, 1, blankPage, blankPage]);
    });

    test('aralık seçimi: seçimdeki sıra', () {
      final p = manualDuplexPasses([4, 5, 6]);
      expect(p.fronts, [4, 6]);
      expect(p.backs, [5, blankPage]);
    });
  });

  group('kâğıda yerleştirme', () {
    final a4 = PaperSize.a4;

    test('A4 sayfa A4 kâğıda sığdırılınca tam kaplar', () {
      final p = placeOnPaper(
        pageWidth: a4.widthPt,
        pageHeight: a4.heightPt,
        paperWidth: a4.widthPt,
        paperHeight: a4.heightPt,
        unitsPerPt: 1,
        fit: true,
      );
      expect(p.rotate, isFalse);
      expect(p.x, closeTo(0, 1e-6));
      expect(p.width, closeTo(a4.widthPt, 1e-6));
    });

    test(
      'otomatik yön: yatay sayfa dikey kâğıtta döner; elle yönde dönmez',
      () {
        final auto = placeOnPaper(
          pageWidth: 842,
          pageHeight: 595,
          paperWidth: 595,
          paperHeight: 842,
          unitsPerPt: 1,
          fit: true,
        );
        expect(auto.rotate, isTrue);
        expect(auto.width, closeTo(595, 1e-6));
        final manual = placeOnPaper(
          pageWidth: 842,
          pageHeight: 595,
          paperWidth: 595,
          paperHeight: 842,
          unitsPerPt: 1,
          fit: true,
          orientation: PrintOrientation.portrait,
        );
        expect(manual.rotate, isFalse);
        expect(manual.width, closeTo(595, 1e-6));
        expect(manual.height, closeTo(595 * 595 / 842, 1e-6));
        expect(manual.y, greaterThan(0), reason: 'dikeyde ortalanır');
      },
    );

    test('yazdırılabilir alana sığdırma ve ortalama', () {
      final p = placeOnPaper(
        pageWidth: 100,
        pageHeight: 100,
        paperWidth: 300,
        paperHeight: 400,
        unitsPerPt: 1,
        fit: true,
        area: (x: 10, y: 20, width: 280, height: 360),
      );
      expect((p.x, p.y, p.width, p.height), (10, 60, 280, 280));
    });

    test('gerçek boyut: dpi ile ölçeklenir, kâğıtta ortalanır', () {
      // A5 sayfa, A4 kâğıt, 300 dpi.
      const dpi = 300.0;
      final paper = (
        width: a4.widthPt * dpi / 72,
        height: a4.heightPt * dpi / 72,
      );
      final p = placeOnPaper(
        pageWidth: PaperSize.a5.widthPt,
        pageHeight: PaperSize.a5.heightPt,
        paperWidth: paper.width,
        paperHeight: paper.height,
        unitsPerPt: dpi / 72,
        fit: false,
      );
      expect(p.width, closeTo(148 / 25.4 * dpi, 0.01));
      expect(p.x, closeTo((paper.width - p.width) / 2, 1e-6));
    });

    test('özel ölçek: gerçek boyutun katı, ortada; taşma', () {
      final half = placeOnPaper(
        pageWidth: a4.widthPt,
        pageHeight: a4.heightPt,
        paperWidth: a4.widthPt,
        paperHeight: a4.heightPt,
        unitsPerPt: 1,
        fit: false,
        scale: 0.5,
      );
      expect(half.width, closeTo(a4.widthPt / 2, 1e-6));
      expect(half.height, closeTo(a4.heightPt / 2, 1e-6));
      expect(half.x, closeTo(a4.widthPt / 4, 1e-6));
      expect(half.y, closeTo(a4.heightPt / 4, 1e-6));
      expect(
        overflowsPaper(half, paperWidth: a4.widthPt, paperHeight: a4.heightPt),
        isFalse,
      );
      final big = placeOnPaper(
        pageWidth: a4.widthPt,
        pageHeight: a4.heightPt,
        paperWidth: a4.widthPt,
        paperHeight: a4.heightPt,
        unitsPerPt: 300 / 72,
        fit: false,
        scale: 1.2,
      );
      expect(big.width, closeTo(a4.widthPt * 300 / 72 * 1.2, 1e-6));
      expect(
        overflowsPaper(
          big,
          paperWidth: a4.widthPt * 300 / 72,
          paperHeight: a4.heightPt * 300 / 72,
        ),
        isTrue,
      );
      // Sığdırmada ölçek kullanılmaz.
      final fit = placeOnPaper(
        pageWidth: a4.widthPt,
        pageHeight: a4.heightPt,
        paperWidth: a4.widthPt,
        paperHeight: a4.heightPt,
        unitsPerPt: 1,
        fit: true,
        scale: 0.5,
      );
      expect(fit.width, closeTo(a4.widthPt, 1e-6));
    });

    test('kâğıt yönü', () {
      final l = orientedPaper(210, 297, PrintOrientation.landscape);
      expect((l.width, l.height), (297, 210));
      final p = orientedPaper(297, 210, PrintOrientation.auto);
      expect((p.width, p.height), (210, 297));
    });
  });
}
