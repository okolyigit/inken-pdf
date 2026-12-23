import 'dart:math' as math;

/// Yazdırmada kâğıt boyutu; ölçüler mm, dikey.
enum PaperSize {
  a4(210, 297),
  a3(297, 420),
  a5(148, 210),
  letter(215.9, 279.4),
  legal(215.9, 355.6);

  const PaperSize(this.widthMm, this.heightMm);
  final double widthMm;
  final double heightMm;

  /// Nokta (1/72 inç) cinsinden.
  double get widthPt => widthMm / 25.4 * 72;
  double get heightPt => heightMm / 25.4 * 72;
}

/// Kâğıdın yönü. [auto]: kâğıt dikey, yatay sayfalar kâğıda sığsın diye
/// döndürülür.
enum PrintOrientation { auto, portrait, landscape }

/// Çift taraflı yazdırma.
enum PrintDuplex { off, longEdge, shortEdge }

/// "1-3, 5" gibi bir aralığı 0'dan sayfa sıralarına çevirir (sırası ve
/// tekrarı korunur: "3-1" geriye doğru). Boş ya da geçersizse veya bir
/// sayfa [pageCount]'u aşıyorsa `null`.
List<int>? parsePageRanges(String text, int pageCount) {
  final parts = text
      .split(RegExp(r'[,;]'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty || pageCount < 1) return null;
  final pages = <int>[];
  for (final part in parts) {
    final m = RegExp(r'^(\d+)\s*(?:[-–]\s*(\d+))?$').firstMatch(part);
    if (m == null) return null;
    final from = int.parse(m.group(1)!);
    final to = m.group(2) == null ? from : int.parse(m.group(2)!);
    if (from < 1 || to < 1 || from > pageCount || to > pageCount) return null;
    final step = to >= from ? 1 : -1;
    for (var p = from; ; p += step) {
      pages.add(p - 1);
      if (p == to) break;
    }
  }
  return pages;
}

/// Yazıcıya gidecek sayfa sırası: [reverse] sırayı çevirir; [copies]
/// kopya, [collate] ile takım takım (1 2 3 1 2 3), değilse sayfa sayfa
/// (1 1 2 2 3 3).
List<int> printSequence(
  List<int> pages, {
  int copies = 1,
  bool collate = true,
  bool reverse = false,
}) {
  final order = reverse ? pages.reversed.toList() : pages;
  final n = math.max(1, copies);
  if (n == 1) return List.of(order);
  return collate
      ? [for (var c = 0; c < n; c++) ...order]
      : [
          for (final p in order)
            for (var c = 0; c < n; c++) p,
        ];
}

/// Yazdırma sırasında boş sayfa: elle çift taraflıda arka yüzü olmayan
/// son kâğıt için (kâğıt yazıcıdan boş geçer, ön ve arka yüzler eşleşir).
const blankPage = -1;

/// Seçilen sayfalardan hangileri basılır.
enum PrintSides { all, odd, even }

/// [pages] içinden [sides]: tek / çift, seçimdeki sıraya göre sayılır
/// (1., 3., 5.… ya da 2., 4.…), sayfa numarasına göre değil; aralık 2–7'de
/// "tek" 2, 4, 6'dır. Elle çift taraflıda ön ve arka yüz böyle eşleşir.
List<int> pickSides(List<int> pages, PrintSides sides) => switch (sides) {
  PrintSides.all => List.of(pages),
  PrintSides.odd => [for (var i = 0; i < pages.length; i += 2) pages[i]],
  PrintSides.even => [for (var i = 1; i < pages.length; i += 2) pages[i]],
};

/// Yazıcının kendi çift taraflısında sayfa sırası. Kopyalar ve ters sıra
/// sayfa sayfa değil kâğıt kâğıt uygulanır: harmanlanmayan kopyada
/// (1 2) (1 2) (3 4) (3 4), aynı sayfa bir kâğıdın iki yüzüne düşmez.
/// Sayfa sayısı tekse son kâğıdın arkası [blankPage]; sonraki kopya yeni
/// kâğıttan başlar. Sıranın en sonundaki boş sayfa yazılmaz.
List<int> duplexSequence(
  List<int> pages, {
  int copies = 1,
  bool collate = true,
  bool reverse = false,
}) {
  final sheets = [
    for (var i = 0; i < pages.length; i += 2)
      (front: pages[i], back: i + 1 < pages.length ? pages[i + 1] : blankPage),
  ];
  final order = printSequence(
    [for (var i = 0; i < sheets.length; i++) i],
    copies: copies,
    collate: collate,
    reverse: reverse,
  );
  final result = [
    for (final s in order) ...[sheets[s].front, sheets[s].back],
  ];
  if (result.isNotEmpty && result.last == blankPage) result.removeLast();
  return result;
}

/// Elle çift taraflı yazdırmanın iki geçişi: önce ön yüzler (seçimdeki 1.,
/// 3., 5.… sayfa), kâğıtlar çevrilip yeniden takılınca arka yüzler (2., 4.…).
/// Arka yüz listesi ön yüzlerle kâğıt kâğıt eşleşir; sayfa sayısı tekse son
/// kâğıdın arka yüzü [blankPage]. [copies] ve [collate] iki geçişe aynı
/// uygulanır. [reverseBacks]: arka yüzler ters sırada (kâğıt destesini
/// yazıcı ters sırayla çekiyorsa).
({List<int> fronts, List<int> backs}) manualDuplexPasses(
  List<int> pages, {
  int copies = 1,
  bool collate = true,
  bool reverseBacks = false,
}) {
  // Ön yüz sırası → o kâğıdın arka yüzü.
  final sheets = [
    for (var i = 0; i < pages.length; i += 2)
      (front: pages[i], back: i + 1 < pages.length ? pages[i + 1] : blankPage),
  ];
  final order = printSequence(
    [for (var i = 0; i < sheets.length; i++) i],
    copies: copies,
    collate: collate,
  );
  final backs = [for (final s in order) sheets[s].back];
  return (
    fronts: [for (final s in order) sheets[s].front],
    backs: reverseBacks ? backs.reversed.toList() : backs,
  );
}

/// Kâğıdın, [orientation]'a göre yönlendirilmiş boyutu (aynı birimde).
({double width, double height}) orientedPaper(
  double width,
  double height,
  PrintOrientation orientation,
) {
  final landscape = orientation == PrintOrientation.landscape;
  final w = math.min(width, height), h = math.max(width, height);
  return landscape ? (width: h, height: w) : (width: w, height: h);
}

/// Bir sayfanın kâğıttaki yeri: dikdörtgen (kâğıdın sol üstünden, kâğıt
/// birimiyle) ve sayfa çeyrek tur döndürülerek mi basılacağı.
typedef PagePlacement = ({
  double x,
  double y,
  double width,
  double height,
  bool rotate,
});

/// [pageWidth] × [pageHeight] pt sayfayı yönlendirilmiş [paperWidth] ×
/// [paperHeight] kâğıda yerleştirir; [unitsPerPt] kâğıt biriminin bir
/// noktadaki karşılığı (ör. 300 dpi: 300 / 72).
///
/// [fit]: yazdırılabilir alana ([area], kâğıt biriminde; yoksa kâğıdın
/// tamamı) oranı korunarak sığdırılır, ortalanır. Değilse gerçek boyutun
/// [scale] katı (1: gerçek boyut, 0,8: %80): kâğıdın ortasında, taşan kısım
/// kesilir.
///
/// [orientation] otomatikse ve sayfa ile kâğıdın yönü farklıysa sayfa
/// döndürülür; elle seçilen yönde döndürülmez.
PagePlacement placeOnPaper({
  required double pageWidth,
  required double pageHeight,
  required double paperWidth,
  required double paperHeight,
  required double unitsPerPt,
  required bool fit,
  double scale = 1,
  PrintOrientation orientation = PrintOrientation.auto,
  ({double x, double y, double width, double height})? area,
}) {
  final rotate =
      orientation == PrintOrientation.auto &&
      pageWidth != pageHeight &&
      paperWidth != paperHeight &&
      (pageWidth > pageHeight) != (paperWidth > paperHeight);
  final w = rotate ? pageHeight : pageWidth;
  final h = rotate ? pageWidth : pageHeight;
  final box = area ?? (x: 0.0, y: 0.0, width: paperWidth, height: paperHeight);
  if (fit) {
    final s = math.min(box.width / w, box.height / h);
    final pw = w * s, ph = h * s;
    return (
      x: box.x + (box.width - pw) / 2,
      y: box.y + (box.height - ph) / 2,
      width: pw,
      height: ph,
      rotate: rotate,
    );
  }
  final pw = w * unitsPerPt * scale, ph = h * unitsPerPt * scale;
  return (
    x: (paperWidth - pw) / 2,
    y: (paperHeight - ph) / 2,
    width: pw,
    height: ph,
    rotate: rotate,
  );
}

/// Özel ölçeğin sınırları (yüzde).
const minPrintScalePercent = 25;
const maxPrintScalePercent = 400;

/// [place] kâğıdın ([paperWidth] × [paperHeight], aynı birimde) dışına
/// taşıyor mu (yarım birimden fazla; yuvarlama payı).
bool overflowsPaper(
  PagePlacement place, {
  required double paperWidth,
  required double paperHeight,
}) =>
    place.x < -0.5 ||
    place.y < -0.5 ||
    place.x + place.width > paperWidth + 0.5 ||
    place.y + place.height > paperHeight + 0.5;
