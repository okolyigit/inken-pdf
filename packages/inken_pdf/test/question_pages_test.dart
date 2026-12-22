// Soru çözümü ve planlayıcı sayfaları: zemin PDF'e çizilir (gerçek PDFium
// ile render).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:inken_core/inken_core.dart';
import 'package:inken_pdf/inken_pdf.dart';

import 'pdfium_test_helper.dart';

const _a4 = (595.28, 841.89);

/// `INKEN_TEST_OUT=<klasör>` verilirse çıktı PDF'i oraya yazılır.
void _dump(String name, Uint8List pdf) {
  final dir = Platform.environment['INKEN_TEST_OUT'];
  if (dir == null) return;
  File('$dir/$name').writeAsBytesSync(pdf);
}

/// [pages] eklenmiş sayfalar olarak kaydedilip yeniden açılmış PDF.
({Uint8List pdf, InkenDocument model}) _save(List<PageLayer> pages) {
  final src = fixture('two_pages.pdf');
  final base = InkenDocument.forPdf(pageSizes(src));
  final doc = base.copyWith(pages: [...pages, ...base.pages]);
  final r = writeInkenPdf((src, encodeInkenDocument(doc)));
  return (
    pdf: readInkenPdf(r.pdf).displayPdf,
    model: decodeInkenDocument(r.inkenJson),
  );
}

int _red(int rgb) => rgb >> 16 & 255;

/// Dikey kenarın ([x], [y]) çevresindeki 5 pikselde en koyu kırmızı.
int _edge(Rendered img, double x, double y) =>
    [for (var dx = -2; dx <= 2; dx++) _red(img.rgb(x.floor() + dx, y.round()))]
        .reduce((a, b) => a < b ? a : b);

/// [r] dikdörtgenindeki (kenarlardan [inset] içeride) en koyu kırmızı.
int _darkest(Rendered img, TemplateRect r, {double inset = 2}) {
  var min = 255;
  for (var y = (r.y + inset).ceil(); y < r.y + r.height - inset; y++) {
    for (var x = (r.x + inset).ceil(); x < r.x + r.width - inset; x++) {
      final v = _red(img.rgb(x, y));
      if (v < min) min = v;
    }
  }
  return min;
}

/// Düzenin kapalı çerçeveleri (sınırlayıcı kutu).
List<TemplateRect> _frames(PageTemplate t, double w, double h) => [
  for (final p in templateLayout(t, w, h))
    if (p.stroke == TemplateStroke.frame && p.closed)
      (
        x: p.points.map((q) => q.$1).reduce((a, b) => a < b ? a : b),
        y: p.points.map((q) => q.$2).reduce((a, b) => a < b ? a : b),
        width:
            p.points.map((q) => q.$1).reduce((a, b) => a > b ? a : b) -
            p.points.map((q) => q.$1).reduce((a, b) => a < b ? a : b),
        height:
            p.points.map((q) => q.$2).reduce((a, b) => a > b ? a : b) -
            p.points.map((q) => q.$2).reduce((a, b) => a < b ? a : b),
      ),
];

void main() {
  setUpPdfium();

  const questions = [
    PageTemplate.questions1,
    PageTemplate.questions2,
    PageTemplate.questions3,
    PageTemplate.questions4,
    PageTemplate.questions5,
  ];

  test('soru kutusu boş, çerçevesi var; çözüm alanı hafif kareli', () {
    final saved = _save([
      for (final t in questions)
        PageLayer(template: t, width: _a4.$1, height: _a4.$2),
      PageLayer(template: PageTemplate.grid, width: _a4.$1, height: _a4.$2),
    ]);
    _dump('question-pages.pdf', saved.pdf);
    expect(saved.model.pages.take(5).map((p) => p.template), questions);
    final grid = render(saved.pdf, 5);
    final gridDarkest = _darkest(grid, (
      x: 0,
      y: 0,
      width: _a4.$1,
      height: _a4.$2,
    ));
    for (final (i, t) in questions.indexed) {
      final img = render(saved.pdf, i);
      final frames = _frames(t, _a4.$1, _a4.$2);
      final q = frames[0];
      // Soru kutusunun içi bembeyaz: numara, metin yok.
      expect(_darkest(img, q), 255, reason: '${t.name} soru kutusu boş');
      // Sol kenar çerçevesi görünür.
      final edge = _edge(img, q.x, q.y + q.height / 2);
      expect(edge, lessThan(235), reason: '${t.name} çerçeve');
      // Çözüm alanında kare çizgisi var ama temel karelinin çizgisinden açık.
      final sol = t == PageTemplate.questions1
          ? (x: q.x + q.width + 10, y: q.y, width: 100.0, height: 100.0)
          : frames[1];
      final d = _darkest(img, sol);
      expect(d, lessThan(255), reason: '${t.name} kareler');
      expect(d, greaterThan(gridDarkest), reason: '${t.name} kareler hafif');
    }
  });

  test('tek soruda kutunun altı da kareli (L biçimi)', () {
    final saved = _save([
      PageLayer(
        template: PageTemplate.questions1,
        width: _a4.$1,
        height: _a4.$2,
      ),
    ]);
    final img = render(saved.pdf, 0);
    final q = _frames(PageTemplate.questions1, _a4.$1, _a4.$2)[0];
    final below = (
      x: q.x,
      y: q.y + q.height + 20,
      width: q.width,
      height: 100.0,
    );
    expect(_darkest(img, below), lessThan(255));
    expect(q.y + q.height, lessThan(_a4.$2 / 2));
  });

  test('yatay ve renkli kâğıtta yazılır; siyah kâğıtta çerçeve açık renk', () {
    final saved = _save([
      PageLayer(
        template: PageTemplate.questions3,
        width: _a4.$2,
        height: _a4.$1,
      ),
      PageLayer(
        template: PageTemplate.questions2,
        width: _a4.$1,
        height: _a4.$2,
        color: PageColor.black,
      ),
      PageLayer(
        template: PageTemplate.questions4,
        width: _a4.$1,
        height: _a4.$2,
        color: PageColor.straw,
      ),
    ]);
    final size = pageSizes(saved.pdf).first;
    expect(size.width, closeTo(_a4.$2, 0.01));
    expect(size.height, closeTo(_a4.$1, 0.01));
    final dark = render(saved.pdf, 1);
    final q = _frames(PageTemplate.questions2, _a4.$1, _a4.$2)[0];
    final inside = _red(dark.rgb((q.x + 30).round(), (q.y + 30).round()));
    final edge = [
      for (var dx = -2; dx <= 2; dx++)
        _red(dark.rgb(q.x.floor() + dx, (q.y + q.height / 2).round())),
    ].reduce((a, b) => a > b ? a : b);
    expect(inside, lessThan(40), reason: 'siyah zemin');
    expect(edge, greaterThan(inside + 20), reason: 'çerçeve zeminden açık');
  });

  test('planlayıcılar: çerçeve ve yazı satırları; gün sütunu, şerit boş', () {
    const planners = [
      PageTemplate.plannerDaily,
      PageTemplate.plannerWeekly,
      PageTemplate.plannerMonthly,
    ];
    final saved = _save([
      for (final t in planners)
        PageLayer(template: t, width: _a4.$1, height: _a4.$2),
      for (final t in planners)
        PageLayer(template: t, width: _a4.$2, height: _a4.$1),
      PageLayer(
        template: PageTemplate.plannerWeekly,
        width: _a4.$1,
        height: _a4.$2,
        color: PageColor.black,
      ),
    ]);
    _dump('planner-pages.pdf', saved.pdf);
    expect(saved.model.pages.take(3).map((p) => p.template), planners);
    for (final (i, t) in planners.indexed) {
      final img = render(saved.pdf, i);
      final f = _frames(t, _a4.$1, _a4.$2);
      // Üstteki şerit / ilk satır çerçeveli.
      expect(
        _edge(img, f[0].x, f[0].y + f[0].height / 2),
        lessThan(235),
        reason: t.name,
      );
    }
    // Haftalık: gün sütunu boş (metin yok), sağında yazı satırları var.
    final week = render(saved.pdf, 1);
    final row = _frames(PageTemplate.plannerWeekly, _a4.$1, _a4.$2)[0];
    final label = (
      x: row.x,
      y: row.y,
      width: 2 * templateCm,
      height: row.height,
    );
    expect(_darkest(week, label), 255, reason: 'gün sütunu boş');
    final lines = (
      x: row.x + 2 * templateCm,
      y: row.y,
      width: row.width - 2 * templateCm,
      height: row.height,
    );
    final d = _darkest(week, lines);
    expect(d, lessThan(250), reason: 'yazı satırları görünür');
    // Aylık: başlık şeridi boş.
    final month = render(saved.pdf, 2);
    final head = _frames(PageTemplate.plannerMonthly, _a4.$1, _a4.$2)[0];
    expect(_darkest(month, head), 255, reason: 'ay şeridi boş');
    // Siyah kâğıtta yazı satırları zeminden açık.
    final dark = render(saved.pdf, 6);
    expect(_darkest(dark, label), lessThan(40), reason: 'siyah zemin');
    final brightest = [
      for (var y = lines.y.ceil() + 2; y < lines.y + lines.height - 2; y++)
        _red(dark.rgb((lines.x + 40).round(), y)),
    ].reduce((a, b) => a > b ? a : b);
    expect(brightest, greaterThan(30), reason: 'satır seçilir');
  });
}
