import 'model.dart';

/// Araya eklenen sayfaların çizgi / kutu düzeni (soru çözümü ve planlayıcı
/// sayfaları). Geometri burada, sayfa uzayında (pt, orijin sol üst, y
/// aşağı); `inken_pdf` aynı listeyi sayfa içeriğine çizer. Hiçbir zeminde
/// metin yoktur: yalnızca çerçeve ve çizgi.
///
/// Temel zeminler (boş, kareli, noktalı, çizgili, koordinat) burada değil,
/// `inken_pdf`'te sayfa boyunca çizilir; onlar için liste boştur.

/// 1 cm (pt).
const double templateCm = 28.35;

/// Kenar payı: 1,5 cm.
const double templateMargin = 1.5 * templateCm;

/// Bloklar arası boşluk: 0,6 cm.
const double templateGap = 0.6 * templateCm;

/// Çözüm alanındaki karenin kenarı: 5 mm.
const double templateSquare = 0.5 * templateCm;

/// Planlayıcıda yazı satırı aralığı: 0,8 cm.
const double templateRuleStep = 0.8 * templateCm;

/// Soru kutusunun satır genişliğindeki payı (2–5 soru) ve tek soruda
/// genişlikteki payı.
const double questionBoxShare = 0.45;

/// Çizginin görünüşü. Renk ve kalınlık kâğıt rengine göre `inken_pdf`'te.
enum TemplateStroke {
  /// İnce çerçeve (soru kutusu, çözüm alanının dış hattı).
  frame,

  /// Çözüm alanının çok hafif kare çizgileri.
  grid,

  /// Planlayıcının yazı satırları: kare çizgisinden bir tık belirgin.
  rule,

  /// Temel zeminlerin (kareli, çizgili, koordinat) 1 cm çizgileri.
  /// `templateLayout` üretmez; zemini çizen kod kullanır.
  base,

  /// Koordinat düzlemi zemininin eksenleri.
  axis,

  /// Noktalı zeminin noktaları (dolgu rengi; kalınlık yarıçaptır).
  dot,
}

/// Zemin çizgisinin rengi (`0xAARRGGBB`) ve kalınlığı (pt), kâğıt rengine
/// göre. PDF ve uygulamadaki küçük resimler aynı tabloyu kullanır.
({int argb, double width}) templateInk(TemplateStroke stroke, PageColor paper) {
  final dark = paper == PageColor.black;
  return switch (stroke) {
    TemplateStroke.frame => (
      argb: switch (paper) {
        PageColor.white => 0xFF8A93A3,
        PageColor.black => 0xFF6B7380,
        PageColor.straw => 0xFF8A7F63,
      },
      width: 0.5,
    ),
    TemplateStroke.grid => (
      argb: switch (paper) {
        PageColor.white => 0xFFE4E9F1,
        PageColor.black => 0xFF262B33,
        PageColor.straw => 0xFFE2D09A,
      },
      width: 0.3,
    ),
    TemplateStroke.rule => (
      argb: switch (paper) {
        PageColor.white => 0xFFCDD5E2,
        PageColor.black => 0xFF3A414C,
        PageColor.straw => 0xFFCDBA82,
      },
      width: 0.4,
    ),
    TemplateStroke.base => (argb: dark ? 0xFF465264 : 0xFFC8D7EB, width: 0.5),
    TemplateStroke.axis => (argb: dark ? 0xFFAAB4C8 : 0xFF5A6478, width: 1),
    TemplateStroke.dot => (argb: dark ? 0xFF647087 : 0xFF96A5BE, width: 0.8),
  };
}

/// Bir çizgi ya da kapalı çokgen.
class TemplatePath {
  const TemplatePath(this.stroke, this.points, {this.closed = false});

  final TemplateStroke stroke;

  /// Köşeler (x, y), sayfa uzayında.
  final List<(double, double)> points;

  /// Son noktadan ilkine dönülür mü (çerçeve)?
  final bool closed;

  @override
  String toString() =>
      'TemplatePath(${stroke.name}, $points'
      '${closed ? ', closed' : ''})';
}

/// Eksenlere paralel dikdörtgen (sayfa uzayı).
typedef TemplateRect = ({double x, double y, double width, double height});

/// [template] zeminli [width] × [height] sayfanın çizgileri. Temel
/// zeminlerde boştur.
List<TemplatePath> templateLayout(
  PageTemplate template,
  double width,
  double height,
) {
  final count = questionCount(template);
  final planner = isPlanner(template);
  if (count == 0 && !planner) return const [];
  final area = (
    x: templateMargin,
    y: templateMargin,
    width: width - 2 * templateMargin,
    height: height - 2 * templateMargin,
  );
  // Düzen sığmayacak kadar küçük sayfada zemin boş kalır.
  if (area.width < 6 * templateCm || area.height < 6 * templateCm) {
    return const [];
  }
  final landscape = width > height;
  return switch (template) {
    PageTemplate.plannerDaily => _daily(area, landscape),
    PageTemplate.plannerWeekly => _weekly(area, landscape),
    PageTemplate.plannerMonthly => _monthly(area, landscape),
    _ => count == 1 ? _oneQuestion(area) : _questionRows(area, count),
  };
}

/// Planlayıcı sayfası mı (günlük, haftalık, aylık)?
bool isPlanner(PageTemplate template) => switch (template) {
  PageTemplate.plannerDaily ||
  PageTemplate.plannerWeekly ||
  PageTemplate.plannerMonthly => true,
  _ => false,
};

/// Soru sayfasının soru sayısı (1–5); soru sayfası değilse 0.
int questionCount(PageTemplate template) => switch (template) {
  PageTemplate.questions1 => 1,
  PageTemplate.questions2 => 2,
  PageTemplate.questions3 => 3,
  PageTemplate.questions4 => 4,
  PageTemplate.questions5 => 5,
  _ => 0,
};

/// Tek soru: soru kutusu sol üstte, genişliğin %45'i, yüksekliğin yarısı.
/// Kareli çözüm kalan alanı (sağ sütun ve kutunun altı) L biçiminde
/// doldurur; kareler alanın sol üst köşesinden ölçülür, iki parçada
/// hizalıdır.
List<TemplatePath> _oneQuestion(TemplateRect a) {
  final qw = (a.width - templateGap / 2) * questionBoxShare;
  final qh = (a.height - templateGap / 2) * 0.5;
  final x1 = a.x + qw + templateGap / 2;
  final y1 = a.y + qh + templateGap / 2;
  final x2 = a.x + a.width;
  final y2 = a.y + a.height;
  return [
    _frame((x: a.x, y: a.y, width: qw, height: qh)),
    ..._grid((x: x1, y: a.y, width: x2 - x1, height: a.height), a.x, a.y),
    ..._grid((x: a.x, y: y1, width: x1 - a.x, height: y2 - y1), a.x, a.y),
    TemplatePath(TemplateStroke.frame, [
      (x1, a.y),
      (x2, a.y),
      (x2, y2),
      (a.x, y2),
      (a.x, y1),
      (x1, y1),
    ], closed: true),
  ];
}

/// 2–5 soru: alan [count] eşit satıra bölünür (aralarında boşluk); her
/// satırda soru kutusu solda (%45), kareli çözüm sağda.
List<TemplatePath> _questionRows(TemplateRect a, int count) {
  final rowH = (a.height - templateGap * (count - 1)) / count;
  final qw = (a.width - templateGap / 2) * questionBoxShare;
  final sx = a.x + qw + templateGap / 2;
  final sw = a.width - qw - templateGap / 2;
  return [
    for (var i = 0; i < count; i++)
      if (a.y + i * (rowH + templateGap) case final y) ...[
        _frame((x: a.x, y: y, width: qw, height: rowH)),
        ..._grid((x: sx, y: y, width: sw, height: rowH), sx, y),
        _frame((x: sx, y: y, width: sw, height: rowH)),
      ],
  ];
}

TemplatePath _frame(TemplateRect r) => TemplatePath(TemplateStroke.frame, [
  (r.x, r.y),
  (r.x + r.width, r.y),
  (r.x + r.width, r.y + r.height),
  (r.x, r.y + r.height),
], closed: true);

/// [r] içindeki kare çizgileri; kareler ([ox], [oy]) noktasından ölçülür.
/// Kenara yarım noktadan yakın çizgi çizilmez (çerçeveyle çakışır).
Iterable<TemplatePath> _grid(TemplateRect r, double ox, double oy) sync* {
  const eps = 0.5;
  final right = r.x + r.width;
  final bottom = r.y + r.height;
  var x = ox + ((r.x - ox) / templateSquare).floor() * templateSquare;
  for (; x < right - eps; x += templateSquare) {
    if (x > r.x + eps) {
      yield TemplatePath(TemplateStroke.grid, [(x, r.y), (x, bottom)]);
    }
  }
  var y = oy + ((r.y - oy) / templateSquare).floor() * templateSquare;
  for (; y < bottom - eps; y += templateSquare) {
    if (y > r.y + eps) {
      yield TemplatePath(TemplateStroke.grid, [(r.x, y), (right, y)]);
    }
  }
}

// ------------------------------------------------------------ planlayıcı

/// [r]'yi [n] eşit parçaya böler, aralarında [templateGap]: [vertical] ise
/// alt alta, değilse yan yana.
List<TemplateRect> _split(TemplateRect r, int n, {required bool vertical}) {
  final len = ((vertical ? r.height : r.width) - templateGap * (n - 1)) / n;
  return [
    for (var i = 0; i < n; i++)
      vertical
          ? (
              x: r.x,
              y: r.y + i * (len + templateGap),
              width: r.width,
              height: len,
            )
          : (
              x: r.x + i * (len + templateGap),
              y: r.y,
              width: len,
              height: r.height,
            ),
  ];
}

TemplatePath _line(
  TemplateStroke stroke,
  double x1,
  double y1,
  double x2,
  double y2,
) => TemplatePath(stroke, [(x1, y1), (x2, y2)]);

/// [x1]..[x2] arasında, [r]'nin üstünden [step] arayla yazı satırları; alta
/// [step]'in %40'ından yakın satır çizilmez.
Iterable<TemplatePath> _rules(
  TemplateRect r,
  double x1,
  double x2,
  double step,
) sync* {
  for (var y = r.y + step; y < r.y + r.height - step * 0.4; y += step) {
    yield _line(TemplateStroke.rule, x1, y, x2, y);
  }
}

/// Çerçeveli, çizgili alan (not).
List<TemplatePath> _lined(TemplateRect r) => [
  ..._rules(r, r.x, r.x + r.width, templateRuleStep),
  _frame(r),
];

/// Ajanda satırı: solda [labelW] genişliğinde boş gün / saat sütunu (dikey
/// çizgiyle ayrılmış), sağında yazı satırları.
List<TemplatePath> _agendaRow(TemplateRect r, double labelW) => [
  ..._rules(r, r.x + labelW, r.x + r.width, templateRuleStep),
  _line(TemplateStroke.frame, r.x + labelW, r.y, r.x + labelW, r.y + r.height),
  _frame(r),
];

/// Bitişik hücreler (takvim): dış çerçeve ve aradaki çizgiler; ortak
/// kenar bir kez çizilir.
List<TemplatePath> _cells(TemplateRect r, int cols, int rows) => [
  for (var i = 1; i < cols; i++)
    if (r.x + r.width * i / cols case final x)
      _line(TemplateStroke.frame, x, r.y, x, r.y + r.height),
  for (var j = 1; j < rows; j++)
    if (r.y + r.height * j / rows case final y)
      _line(TemplateStroke.frame, r.x, y, r.x + r.width, y),
  _frame(r),
];

/// Haftalık: 7 gün satırı ve bir not satırı. Dikeyde alt alta 8 satır;
/// yatayda iki sütun (4 gün | 3 gün + not), açık ajanda gibi.
List<TemplatePath> _weekly(TemplateRect a, bool landscape) {
  final rows = landscape
      ? [
          for (final c in _split(a, 2, vertical: false))
            ..._split(c, 4, vertical: true),
        ]
      : _split(a, 8, vertical: true);
  return [
    for (final (i, r) in rows.indexed)
      ...(i == 7 ? _lined(r) : _agendaRow(r, 2 * templateCm)),
  ];
}

/// Aylık: üstte boş başlık şeridi, 7 sütunlu gün adı satırı (boş), 7 × 6
/// gün ızgarası; dikeyde altta not şeridi.
List<TemplatePath> _monthly(TemplateRect a, bool landscape) {
  const head = 1.4 * templateCm;
  const days = 0.8 * templateCm;
  final notes = landscape ? 0.0 : 3 * templateCm;
  final top = a.y + head + templateGap;
  final bodyH =
      a.height -
      head -
      templateGap -
      days -
      (notes > 0 ? notes + templateGap : 0);
  return [
    _frame((x: a.x, y: a.y, width: a.width, height: head)),
    ..._cells((x: a.x, y: top, width: a.width, height: days), 7, 1),
    ..._cells((x: a.x, y: top + days, width: a.width, height: bodyH), 7, 6),
    if (notes > 0)
      _frame((
        x: a.x,
        y: a.y + a.height - notes,
        width: a.width,
        height: notes,
      )),
  ];
}

/// Günlük: üstte boş tarih şeridi; saat satırları (yaklaşık 1 cm, solda
/// 1,5 cm boş saat sütunu); yapılacaklar (kutucuklu satırlar) ve not
/// (çizgili). Dikeyde saatler üstte tam genişlikte, altta yapılacaklar ve
/// not yan yana; yatayda saatler solda, sağda yapılacaklar üstte, not altta.
List<TemplatePath> _daily(TemplateRect a, bool landscape) {
  const head = 1.4 * templateCm;
  const row = templateRuleStep;
  const box = 0.35 * templateCm;
  final body = (
    x: a.x,
    y: a.y + head + templateGap,
    width: a.width,
    height: a.height - head - templateGap,
  );
  final TemplateRect hours, tasks, notes;
  if (landscape) {
    final c = _split(body, 2, vertical: false);
    hours = c[0];
    [tasks, notes] = _split(c[1], 2, vertical: true);
  } else {
    final hh = (body.height - 2 * templateGap) * 0.6;
    hours = (x: body.x, y: body.y, width: body.width, height: hh);
    [tasks, notes] = _split(
      (
        x: body.x,
        y: body.y + hh + templateGap,
        width: body.width,
        height: body.height - hh - templateGap,
      ),
      2,
      vertical: false,
    );
  }
  final n = (hours.height / templateCm).floor().clamp(1, 1000);
  final step = hours.height / n;
  return [
    _frame((x: a.x, y: a.y, width: a.width, height: head)),
    // Saatler: her satır bir saat.
    for (var k = 1; k < n; k++)
      _line(
        TemplateStroke.rule,
        hours.x,
        hours.y + k * step,
        hours.x + hours.width,
        hours.y + k * step,
      ),
    _line(
      TemplateStroke.frame,
      hours.x + 1.5 * templateCm,
      hours.y,
      hours.x + 1.5 * templateCm,
      hours.y + hours.height,
    ),
    _frame(hours),
    // Yapılacaklar: her satırın solunda boş kutucuk.
    for (
      var y = tasks.y;
      y + row <= tasks.y + tasks.height + 0.5;
      y += row
    ) ...[
      if (y > tasks.y)
        _line(TemplateStroke.rule, tasks.x, y, tasks.x + tasks.width, y),
      _frame((
        x: tasks.x + 0.25 * templateCm,
        y: y + (row - box) / 2,
        width: box,
        height: box,
      )),
    ],
    _frame(tasks),
    ..._lined(notes),
  ];
}
