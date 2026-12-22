import 'package:flutter/material.dart';
import 'package:inken_core/inken_core.dart';
import 'package:lucide_icons_flutter/lucide_icons_200.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/tokens.dart';
import '../ink/tool_options.dart' show Segmented;
import 'page_templates.dart';

/// "Sayfa ekle" penceresi: zeminler küçük resimli gruplarda (Temel ·
/// Planlayıcı · Soru çözümü), üstte yön ve kâğıt rengi. Küçük resme
/// dokunmak seçilen zemini döndürür ve pencereyi kapatır; vazgeçilirse
/// `null`. Yön ve renk değişince [onOrientation] / [onColor] hemen
/// çağrılır (belge açık kaldıkça hatırlanır). [index]: sayfanın ekleneceği
/// konum (0: ilk sayfanın önü, n: n. sayfanın arkası); altta not olarak
/// yazılır. [last]: son eklenen zemin, vurgulanır. Telefonda tam ekran.
Future<PageTemplate?> showPageInsertDialog(
  BuildContext context, {
  required int index,
  required PageOrientation orientation,
  required ValueChanged<PageOrientation> onOrientation,
  required PageColor color,
  required ValueChanged<PageColor> onColor,
  PageTemplate? last,
}) {
  final phone = InkenLayout.of(context) == InkenLayout.phone;
  return showDialog<PageTemplate>(
    context: context,
    builder: (context) {
      final dialog = PageInsertDialog(
        index: index,
        orientation: orientation,
        onOrientation: onOrientation,
        color: color,
        onColor: onColor,
        last: last,
        phone: phone,
      );
      if (phone) return Dialog.fullscreen(child: dialog);
      return Dialog(
        insetPadding: const EdgeInsets.all(Space.s6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
          child: dialog,
        ),
      );
    },
  );
}

/// Penceredeki zemin grupları, sırasıyla.
List<(String, List<PageTemplate>)> pageTemplateGroups(AppLocalizations l10n) =>
    [
      (l10n.insertGroupBasic, basicPageTemplates),
      (
        l10n.insertGroupPlanner,
        const [
          PageTemplate.plannerDaily,
          PageTemplate.plannerWeekly,
          PageTemplate.plannerMonthly,
        ],
      ),
      (
        l10n.insertGroupQuestions,
        const [
          PageTemplate.questions1,
          PageTemplate.questions2,
          PageTemplate.questions3,
          PageTemplate.questions4,
          PageTemplate.questions5,
        ],
      ),
    ];

/// Grup içinde kısa ad: grup başlığı türü söylüyor ("Günlük", "2 soru").
String _shortLabel(AppLocalizations l10n, PageTemplate t) => switch (t) {
  PageTemplate.plannerDaily => l10n.templateShortDaily,
  PageTemplate.plannerWeekly => l10n.templateShortWeekly,
  PageTemplate.plannerMonthly => l10n.templateShortMonthly,
  _ when questionCount(t) > 0 => l10n.templateShortQuestions(questionCount(t)),
  _ => pageTemplateLabel(l10n, t),
};

class PageInsertDialog extends StatefulWidget {
  const PageInsertDialog({
    super.key,
    required this.index,
    required this.orientation,
    required this.onOrientation,
    required this.color,
    required this.onColor,
    this.last,
    this.phone = false,
  });

  final int index;
  final PageOrientation orientation;
  final ValueChanged<PageOrientation> onOrientation;
  final PageColor color;
  final ValueChanged<PageColor> onColor;
  final PageTemplate? last;
  final bool phone;

  @override
  State<PageInsertDialog> createState() => _PageInsertDialogState();
}

class _PageInsertDialogState extends State<PageInsertDialog> {
  late PageOrientation _orientation = widget.orientation;
  late PageColor _color = widget.color;

  void _setOrientation(PageOrientation o) {
    setState(() => _orientation = o);
    widget.onOrientation(o);
  }

  void _setColor(PageColor c) {
    setState(() => _color = c);
    widget.onColor(c);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = context.colors;
    final note = widget.index == 0
        ? l10n.insertNoteBefore
        : l10n.insertNoteAfter(widget.index);

    final options = Wrap(
      spacing: Space.s6,
      runSpacing: Space.s3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _Labeled(
          label: l10n.insertOrientation,
          // Bölümlü seçim genişliği doldurur: satırda sabit genişlik.
          child: SizedBox(
            width: 232,
            child: Segmented<PageOrientation>(
              dense: true,
              value: _orientation,
              onChanged: _setOrientation,
              options: [
                (
                  PageOrientation.portrait,
                  LucideIcons200.rectangleVertical,
                  l10n.orientationPortrait,
                ),
                (
                  PageOrientation.landscape,
                  LucideIcons200.rectangleHorizontal,
                  l10n.orientationLandscape,
                ),
              ],
            ),
          ),
        ),
        _Labeled(
          label: l10n.insertPaper,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final p in PageColor.values)
                _PaperSwatch(
                  color: p,
                  selected: p == _color,
                  label: pageColorLabel(l10n, p),
                  onTap: () => _setColor(p),
                ),
            ],
          ),
        ),
      ],
    );

    final groups = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (name, templates) in pageTemplateGroups(l10n)) ...[
          Padding(
            padding: const EdgeInsets.only(top: Space.s3, bottom: Space.s1),
            child: Text(
              name,
              style: InkenText.label.copyWith(
                color: c.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Wrap(
            spacing: Space.s2,
            runSpacing: Space.s2,
            children: [
              for (final t in templates)
                _TemplateButton(
                  template: t,
                  orientation: _orientation,
                  color: _color,
                  selected: t == widget.last,
                  label: _shortLabel(l10n, t),
                  semanticLabel: pageTemplateLabel(l10n, t),
                  onTap: () => Navigator.pop(context, t),
                ),
            ],
          ),
        ],
      ],
    );

    final noteText = Text(
      note,
      key: const ValueKey('page-insert-note'),
      style: InkenText.label.copyWith(color: c.inkMuted),
    );

    if (widget.phone) {
      return Scaffold(
        backgroundColor: c.surface,
        appBar: AppBar(
          backgroundColor: c.surface,
          leading: IconButton(
            key: const ValueKey('page-insert-cancel'),
            tooltip: l10n.cancel,
            icon: const Icon(LucideIcons200.x),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(l10n.insertPage),
        ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.all(Space.s4),
            children: [
              options,
              groups,
              const SizedBox(height: Space.s4),
              noteText,
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.s6,
        Space.s4,
        Space.s4,
        Space.s4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons200.filePlus2, color: c.inkMuted),
              const SizedBox(width: Space.s3),
              Expanded(
                child: Text(
                  l10n.insertPage,
                  style: InkenText.heading.copyWith(color: c.ink),
                ),
              ),
              IconButton(
                key: const ValueKey('page-insert-close'),
                tooltip: l10n.cancel,
                icon: const Icon(LucideIcons200.x),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: Space.s3),
          Padding(
            padding: const EdgeInsets.only(right: Space.s2),
            child: options,
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(right: Space.s2),
              child: groups,
            ),
          ),
          const SizedBox(height: Space.s3),
          Row(
            children: [
              Expanded(child: noteText),
              TextButton(
                key: const ValueKey('page-insert-cancel'),
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Solda soluk etiket, sağında denetim.
class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: InkenText.label.copyWith(
          color: context.colors.inkMuted,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(width: Space.s3),
      child,
    ],
  );
}

/// Kâğıt rengi yuvarlağı; seçiliyse `brand` halka.
class _PaperSwatch extends StatelessWidget {
  const _PaperSwatch({
    required this.color,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final PageColor color;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        selected: selected,
        button: true,
        child: InkResponse(
          key: ValueKey('page-insert-color-${color.name}'),
          onTap: onTap,
          radius: Sizes.target / 2,
          child: SizedBox(
            width: Sizes.target,
            height: Sizes.target,
            child: Center(
              child: Container(
                width: Sizes.swatch,
                height: Sizes.swatch,
                decoration: BoxDecoration(
                  color: Color(pageColorArgb(color)),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? c.brand : c.line,
                    width: selected ? 2 : 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Zemin küçük resmi düğmesi: 64 px genişlikte sayfa, altında kısa ad.
/// Temel zeminlerde sayfanın ortasından yakın görünüm (desen seçilsin
/// diye birkaç kare); planlayıcı ve soru sayfalarında sayfanın tamamı.
class _TemplateButton extends StatefulWidget {
  const _TemplateButton({
    required this.template,
    required this.orientation,
    required this.color,
    required this.selected,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
  });

  static const double width = 64;

  final PageTemplate template;
  final PageOrientation orientation;
  final PageColor color;
  final bool selected;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  State<_TemplateButton> createState() => _TemplateButtonState();
}

class _TemplateButtonState extends State<_TemplateButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (pw, ph) = switch (widget.orientation) {
      PageOrientation.portrait => (a4Width, a4Height),
      PageOrientation.landscape => (a4Height, a4Width),
    };
    const w = _TemplateButton.width;
    final h = w * ph / pw;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          key: ValueKey('page-insert-${widget.template.name}'),
          onTap: widget.onTap,
          child: Container(
            width: w + 2 * Space.s2,
            padding: const EdgeInsets.all(Space.s2),
            decoration: BoxDecoration(
              color: widget.selected
                  ? c.brandTint
                  : _hover
                  ? c.surfaceHover
                  : null,
              borderRadius: BorderRadius.circular(Radii.md),
              border: Border.all(
                color: widget.selected ? c.brand : Colors.transparent,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: w,
                  height: h,
                  decoration: BoxDecoration(boxShadow: c.shadowTool),
                  child: CustomPaint(
                    painter: TemplateThumbnailPainter(
                      template: widget.template,
                      color: widget.color,
                      pageWidth: pw,
                      pageHeight: ph,
                      closeUp: basicPageTemplates.contains(widget.template),
                    ),
                  ),
                ),
                const SizedBox(height: Space.s1),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: InkenText.caption.copyWith(
                    color: c.ink,
                    fontWeight: widget.selected ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A4 (pt): küçük resimlerin oranı.
const double a4Width = 595.28;
const double a4Height = 841.89;

/// [TemplateThumbnailPainter.closeUp]'ta görünen genişlik (pt): yaklaşık
/// üç kare.
const double closeUpWidth = 3.4 * templateCm;

/// Zeminin küçük resmi: PDF'e yazılanla aynı geometri ve renkler
/// (`templateLayout`, `templateInk`); çizgiler ölçekten bağımsız ince.
/// [closeUp]: sayfanın tamamı yerine ortasından [closeUpWidth] genişlikte
/// bir parça (koordinat düzleminde eksenler ortada kesişir).
class TemplateThumbnailPainter extends CustomPainter {
  const TemplateThumbnailPainter({
    required this.template,
    required this.color,
    required this.pageWidth,
    required this.pageHeight,
    this.closeUp = false,
  });

  final PageTemplate template;
  final PageColor color;
  final double pageWidth;
  final double pageHeight;
  final bool closeUp;

  @override
  void paint(Canvas canvas, Size size) {
    final w = pageWidth, h = pageHeight;
    final viewW = closeUp ? closeUpWidth : w;
    final viewH = viewW * h / w;
    final s = size.width / viewW;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(s)
      ..translate(-(w - viewW) / 2, -(h - viewH) / 2);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..color = Color(pageColorArgb(color)),
    );
    Paint pen(TemplateStroke stroke, double px) {
      final ink = templateInk(stroke, color);
      return Paint()
        ..color = Color(ink.argb)
        ..style = PaintingStyle.stroke
        ..strokeWidth = px / s;
    }

    const step = templateCm;
    void lines({required bool vertical, double ox = 0, double oy = 0}) {
      final path = Path();
      if (vertical) {
        for (var x = ox % step == 0 ? step : ox % step; x < w; x += step) {
          path
            ..moveTo(x, 0)
            ..lineTo(x, h);
        }
      }
      for (var y = oy % step == 0 ? step : oy % step; y < h; y += step) {
        path
          ..moveTo(0, y)
          ..lineTo(w, y);
      }
      canvas.drawPath(path, pen(TemplateStroke.base, closeUp ? 1 : 0.6));
    }

    switch (template) {
      case PageTemplate.grid:
        lines(vertical: true);
      case PageTemplate.lined:
        lines(vertical: false);
      case PageTemplate.coordinate:
        lines(vertical: true, ox: w / 2, oy: h / 2);
        canvas.drawPath(
          Path()
            ..moveTo(w / 2, 0)
            ..lineTo(w / 2, h)
            ..moveTo(0, h / 2)
            ..lineTo(w, h / 2),
          pen(TemplateStroke.axis, 1),
        );
      case PageTemplate.dotted:
        final dot = templateInk(TemplateStroke.dot, color);
        final paint = Paint()..color = Color(dot.argb);
        for (var x = step; x < w; x += step) {
          for (var y = h - step; y > 0; y -= step) {
            canvas.drawCircle(
              Offset(x, y),
              closeUp ? dot.width * 1.5 : 0.7 / s,
              paint,
            );
          }
        }
      default:
        final layout = templateLayout(template, w, h);
        for (final stroke in TemplateStroke.values) {
          final path = Path();
          for (final p in layout) {
            if (p.stroke != stroke) continue;
            path.addPolygon([
              for (final (x, y) in p.points) Offset(x, y),
            ], p.closed);
          }
          canvas.drawPath(
            path,
            pen(stroke, stroke == TemplateStroke.frame ? 1 : 0.6),
          );
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TemplateThumbnailPainter old) =>
      old.template != template ||
      old.color != color ||
      old.pageWidth != pageWidth ||
      old.pageHeight != pageHeight ||
      old.closeUp != closeUp;
}
