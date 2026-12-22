import 'dart:convert';
import 'dart:math' as math;

import 'package:inken_core/inken_core.dart';
import 'package:test/test.dart';

const _a4 = (595.28, 841.89);
const _questions = [
  PageTemplate.questions1,
  PageTemplate.questions2,
  PageTemplate.questions3,
  PageTemplate.questions4,
  PageTemplate.questions5,
];

/// Çokgenin sınırlayıcı kutusu.
TemplateRect _bounds(TemplatePath p) {
  final xs = p.points.map((q) => q.$1);
  final ys = p.points.map((q) => q.$2);
  final x = xs.reduce(math.min), y = ys.reduce(math.min);
  return (
    x: x,
    y: y,
    width: xs.reduce(math.max) - x,
    height: ys.reduce(math.max) - y,
  );
}

bool _overlap(TemplateRect a, TemplateRect b) =>
    a.x < b.x + b.width - 1e-6 &&
    b.x < a.x + a.width - 1e-6 &&
    a.y < b.y + b.height - 1e-6 &&
    b.y < a.y + a.height - 1e-6;

List<TemplatePath> _frames(List<TemplatePath> l) => [
  for (final p in l)
    if (p.stroke == TemplateStroke.frame) p,
];

void main() {
  group('templateLayout', () {
    test('temel zeminlerde liste boş', () {
      for (final t in [
        PageTemplate.blank,
        PageTemplate.grid,
        PageTemplate.dotted,
        PageTemplate.lined,
        PageTemplate.coordinate,
      ]) {
        expect(templateLayout(t, _a4.$1, _a4.$2), isEmpty, reason: t.name);
      }
    });

    test('soru sayısı', () {
      expect(_questions.map(questionCount), [1, 2, 3, 4, 5]);
      expect(questionCount(PageTemplate.grid), 0);
    });

    for (final (w, h, name) in [
      (_a4.$1, _a4.$2, 'dikey'),
      (_a4.$2, _a4.$1, 'yatay'),
    ]) {
      group(name, () {
        for (final (i, t) in _questions.indexed) {
          final n = i + 1;
          test('$n soru: her soruya bir kutu ve bir çözüm alanı', () {
            final frames = _frames(templateLayout(t, w, h));
            expect(frames, hasLength(2 * n));
            expect(frames.every((f) => f.closed), isTrue);
          });

          test('$n soru: her şey kenar payının içinde', () {
            for (final p in templateLayout(t, w, h)) {
              for (final (x, y) in p.points) {
                expect(
                  x,
                  inInclusiveRange(
                    templateMargin - 1e-6,
                    w - templateMargin + 1e-6,
                  ),
                );
                expect(
                  y,
                  inInclusiveRange(
                    templateMargin - 1e-6,
                    h - templateMargin + 1e-6,
                  ),
                );
              }
            }
          });

          test('$n soru: kutular çakışmaz', () {
            final boxes = _frames(templateLayout(t, w, h))
                .map(_bounds)
                .toList();
            // Tek soruda L biçimli çözümün kutusu soru kutusunu da kapsar;
            // orada köşeye bakılır.
            if (n == 1) return;
            for (var a = 0; a < boxes.length; a++) {
              for (var b = a + 1; b < boxes.length; b++) {
                expect(
                  _overlap(boxes[a], boxes[b]),
                  isFalse,
                  reason: '$a / $b',
                );
              }
            }
          });
        }

        test(
          '2–5 soru: soru kutusu solda (%45), çözüm sağında, aynı satırda',
          () {
            for (final t in _questions.skip(1)) {
              final f = _frames(templateLayout(t, w, h)).map(_bounds).toList();
              for (var i = 0; i < f.length; i += 2) {
                final q = f[i], s = f[i + 1];
                expect(q.x, closeTo(templateMargin, 1e-6));
                expect(s.x, closeTo(q.x + q.width + templateGap / 2, 1e-6));
                expect(s.y, q.y);
                expect(s.height, q.height);
                expect(q.width / (q.width + s.width), closeTo(0.45, 1e-6));
                expect(s.x + s.width, closeTo(w - templateMargin, 1e-6));
              }
              // Satırlar aralarında boşlukla alt alta, alana yayılır.
              expect(
                f.last.y + f.last.height,
                closeTo(h - templateMargin, 1e-6),
              );
            }
          },
        );

        test('1 soru: kutu sol üstte, sayfanın yarısında biter; çözüm L', () {
          final l = templateLayout(PageTemplate.questions1, w, h);
          final f = _frames(l);
          final q = _bounds(f[0]);
          expect((q.x, q.y), (templateMargin, templateMargin));
          final mid = h / 2;
          expect(q.y + q.height, closeTo(mid - templateGap / 4, 1e-6));
          final sol = f[1];
          expect(sol.points, hasLength(6));
          // Çözümün kutusu bütün alan.
          final s = _bounds(sol);
          expect(s.width, closeTo(w - 2 * templateMargin, 1e-6));
          expect(s.height, closeTo(h - 2 * templateMargin, 1e-6));
          // Kare çizgileri soru kutusuna girmez.
          for (final g in l.where((p) => p.stroke == TemplateStroke.grid)) {
            expect(_overlap(_bounds(g), q), isFalse, reason: '$g');
          }
        });
      });
    }

    test('kare çizgileri 5 mm arayla, çözüm alanının içinde', () {
      final l = templateLayout(PageTemplate.questions3, _a4.$1, _a4.$2);
      final f = _frames(l).map(_bounds).toList();
      final sol = f[1];
      final vertical = [
        for (final p in l)
          if (p.stroke == TemplateStroke.grid &&
              p.points[0].$1 == p.points[1].$1 &&
              p.points[0].$2 == sol.y)
            p.points[0].$1,
      ];
      expect(vertical, isNotEmpty);
      expect(vertical.first, closeTo(sol.x + templateSquare, 1e-6));
      for (var i = 1; i < vertical.length; i++) {
        expect(vertical[i] - vertical[i - 1], closeTo(templateSquare, 1e-6));
      }
      expect(vertical.last, lessThan(sol.x + sol.width));
      for (final p in l.where((p) => p.stroke == TemplateStroke.grid)) {
        final b = _bounds(p);
        final inside = f.any(
          (r) =>
              b.x >= r.x - 1e-6 &&
              b.y >= r.y - 1e-6 &&
              b.x + b.width <= r.x + r.width + 1e-6 &&
              b.y + b.height <= r.y + r.height + 1e-6,
        );
        expect(inside, isTrue, reason: '$p');
      }
    });

    test('tek soruda iki çözüm parçasının kareleri hizalı', () {
      final l = templateLayout(PageTemplate.questions1, _a4.$1, _a4.$2);
      for (final p in l.where((p) => p.stroke == TemplateStroke.grid)) {
        final (x0, y0) = p.points[0];
        final vertical = x0 == p.points[1].$1;
        final off = ((vertical ? x0 : y0) - templateMargin) / templateSquare;
        expect(off - off.round(), closeTo(0, 1e-6), reason: '$p');
      }
    });

    test('kenar payından küçük sayfada liste boş', () {
      expect(templateLayout(PageTemplate.questions2, 50, 50), isEmpty);
    });
  });

  group('planlayıcılar', () {
    const planners = [
      PageTemplate.plannerDaily,
      PageTemplate.plannerWeekly,
      PageTemplate.plannerMonthly,
    ];
    List<TemplatePath> closed(List<TemplatePath> l) => [
      for (final p in l)
        if (p.stroke == TemplateStroke.frame && p.closed) p,
    ];
    List<TemplatePath> seps(List<TemplatePath> l) => [
      for (final p in l)
        if (p.stroke == TemplateStroke.frame && !p.closed) p,
    ];
    List<TemplatePath> rules(List<TemplatePath> l) => [
      for (final p in l)
        if (p.stroke == TemplateStroke.rule) p,
    ];

    test('isPlanner', () {
      expect(planners.every(isPlanner), isTrue);
      expect(isPlanner(PageTemplate.questions1), isFalse);
      expect(planners.map(questionCount), [0, 0, 0]);
    });

    for (final (w, h, name) in [
      (_a4.$1, _a4.$2, 'dikey'),
      (_a4.$2, _a4.$1, 'yatay'),
    ]) {
      test('$name: her şey kenar payının içinde, kare çizgisi yok', () {
        for (final t in planners) {
          final l = templateLayout(t, w, h);
          expect(l, isNotEmpty, reason: t.name);
          expect(l.where((p) => p.stroke == TemplateStroke.grid), isEmpty);
          for (final p in l) {
            for (final (x, y) in p.points) {
              expect(
                x,
                inInclusiveRange(
                  templateMargin - 1e-6,
                  w - templateMargin + 1e-6,
                ),
                reason: '${t.name} $p',
              );
              expect(
                y,
                inInclusiveRange(
                  templateMargin - 1e-6,
                  h - templateMargin + 1e-6,
                ),
                reason: '${t.name} $p',
              );
            }
          }
        }
      });

      test('$name haftalık: 7 gün satırı + not; gün sütunu ayrılmış', () {
        final l = templateLayout(PageTemplate.plannerWeekly, w, h);
        final rows = closed(l).map(_bounds).toList();
        expect(rows, hasLength(8));
        expect(seps(l), hasLength(7), reason: 'not satırında gün sütunu yok');
        for (final (i, r) in rows.indexed.skip(1)) {
          expect(r.height, closeTo(rows[0].height, 1e-6));
          expect(_overlap(r, rows[i - 1]), isFalse);
        }
        if (w < h) {
          expect(rows.map((r) => r.x).toSet(), {templateMargin});
          expect(
            rows.last.y + rows.last.height,
            closeTo(h - templateMargin, 1e-6),
          );
        } else {
          // İki sütun: 4 gün | 3 gün + not.
          expect(rows.take(4).map((r) => r.x).toSet(), {templateMargin});
          expect(
            rows.skip(4).map((r) => r.x).toSet().single,
            greaterThan(w / 2),
          );
        }
        // Gün satırında yazı çizgileri sütunun sağında.
        final sep = seps(l).first.points.first.$1;
        expect(sep, closeTo(rows[0].x + 2 * templateCm, 1e-6));
        final inRow = rules(l).where(
          (p) =>
              p.points.first.$2 > rows[0].y &&
              p.points.first.$2 < rows[0].y + rows[0].height &&
              p.points.first.$1 < rows[0].x + rows[0].width,
        );
        expect(inRow, isNotEmpty);
        expect(inRow.every((p) => p.points.first.$1 == sep), isTrue);
      });

      test('$name aylık: başlık, gün adları, 7 × 6 gün', () {
        final l = templateLayout(PageTemplate.plannerMonthly, w, h);
        final frames = closed(l).map(_bounds).toList();
        expect(frames, hasLength(w < h ? 4 : 3), reason: 'dikeyde not şeridi');
        // Gün adları 6 + ızgara 6 dikey ve 5 yatay ara çizgi.
        final s = seps(l);
        expect(s, hasLength(17));
        final body = frames[2];
        final vertical = s.where(
          (p) => p.points[0].$1 == p.points[1].$1 && p.points[0].$2 == body.y,
        );
        expect(vertical, hasLength(6));
        for (final (i, p) in vertical.indexed) {
          expect(
            p.points[0].$1,
            closeTo(body.x + body.width * (i + 1) / 7, 1e-6),
          );
        }
      });

      test(
        '$name günlük: tarih şeridi, saatler, kutucuklu yapılacaklar, not',
        () {
          final l = templateLayout(PageTemplate.plannerDaily, w, h);
          final frames = closed(l).map(_bounds).toList();
          final head = frames[0];
          expect(head.height, closeTo(1.4 * templateCm, 1e-6));
          final hours = frames[1];
          expect(hours.y, closeTo(head.y + head.height + templateGap, 1e-6));
          // Saat satırları yaklaşık 1 cm.
          final hourRules = rules(l).where(
            (p) =>
                p.points.first.$2 > hours.y &&
                p.points.first.$2 < hours.y + hours.height &&
                p.points.first.$1 == hours.x,
          );
          final step = hours.height / (hourRules.length + 1);
          expect(step, inInclusiveRange(templateCm, 2 * templateCm));
          // Kutucuklar küçük kare; her yapılacak satırında bir tane.
          final boxes = frames.where(
            (f) =>
                (f.width - 0.35 * templateCm).abs() < 1e-6 &&
                (f.width - f.height).abs() < 1e-6,
          );
          expect(boxes.length, greaterThanOrEqualTo(5));
          final tasks = frames[frames.length - 2];
          final notes = frames.last;
          expect(
            boxes.every(
              (b) =>
                  b.x > tasks.x &&
                  b.y > tasks.y &&
                  b.y + b.height < tasks.y + tasks.height,
            ),
            isTrue,
          );
          expect(_overlap(tasks, notes), isFalse);
          expect(_overlap(hours, tasks), isFalse);
          if (w < h) {
            expect(hours.width, closeTo(w - 2 * templateMargin, 1e-6));
            expect(tasks.y, notes.y, reason: 'yapılacaklar ve not yan yana');
          } else {
            expect(tasks.x, notes.x, reason: 'yapılacaklar üstte, not altta');
            expect(tasks.x, greaterThan(hours.x + hours.width));
          }
        },
      );
    }

    test('küçük sayfada liste boş', () {
      for (final t in planners) {
        expect(templateLayout(t, 200, 200), isEmpty, reason: t.name);
      }
    });
  });

  group('soru ve planlayıcı sayfası kaydı', () {
    test('gidiş-dönüş: zemin korunur, format 5', () {
      final doc = InkenDocument(
        pages: [
          for (final t in [
            ..._questions,
            PageTemplate.plannerDaily,
            PageTemplate.plannerWeekly,
            PageTemplate.plannerMonthly,
          ])
            PageLayer(template: t, width: _a4.$1, height: _a4.$2),
        ],
      );
      final back = decodeInkenDocument(encodeInkenDocument(doc));
      expect(back, doc);
      expect(back.pages.take(5).map((p) => p.template), _questions);
      expect(back.pages.last.template, PageTemplate.plannerMonthly);
      expect(back.formatVersion, 5);
    });

    test('sürüm 4 dosyası olduğu gibi açılır', () {
      final doc = decodeInkenDocument(
        jsonEncode({
          'formatVersion': 4,
          'pages': [
            {'template': 'grid', 'width': 595.28, 'height': 841.89},
          ],
        }),
      );
      expect(doc.formatVersion, currentFormatVersion);
      expect(doc.pages.single.template, PageTemplate.grid);
    });
  });

  group('templateInk', () {
    int lum(int argb) => (argb >> 16 & 255) + (argb >> 8 & 255) + (argb & 255);

    test('açık kâğıtta çerçeve > yazı satırı > kare çizgisi koyuluğu', () {
      for (final paper in [PageColor.white, PageColor.straw]) {
        final frame = lum(templateInk(TemplateStroke.frame, paper).argb);
        final rule = lum(templateInk(TemplateStroke.rule, paper).argb);
        final grid = lum(templateInk(TemplateStroke.grid, paper).argb);
        expect(frame, lessThan(rule), reason: paper.name);
        expect(rule, lessThan(grid), reason: paper.name);
        expect(grid, lessThan(lum(pageColorArgb(paper))), reason: paper.name);
      }
    });

    test('siyah kâğıtta çizgiler zeminden açık, çerçeve en açık', () {
      const paper = PageColor.black;
      final bg = lum(pageColorArgb(paper));
      final frame = lum(templateInk(TemplateStroke.frame, paper).argb);
      final rule = lum(templateInk(TemplateStroke.rule, paper).argb);
      final grid = lum(templateInk(TemplateStroke.grid, paper).argb);
      expect(grid, greaterThan(bg));
      expect(rule, greaterThan(grid));
      expect(frame, greaterThan(rule));
    });

    test('kare çizgisi temel kareliden açık ve ince', () {
      final grid = templateInk(TemplateStroke.grid, PageColor.white);
      final base = templateInk(TemplateStroke.base, PageColor.white);
      expect(lum(grid.argb), greaterThan(lum(base.argb)));
      expect(grid.width, lessThan(base.width));
    });
  });
}
