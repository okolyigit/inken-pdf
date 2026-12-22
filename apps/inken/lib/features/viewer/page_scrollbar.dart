import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:inken_pdf/inken_pdf.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/tokens.dart';
import '../settings/settings_store.dart';

/// Sayfa kaydırma çubuğu gösterilsin mi (Görünüm menüsü)?
class PageScrollbarNotifier extends Notifier<bool> {
  @override
  bool build() =>
      ref.read(settingsStoreProvider).get<bool>('pageScrollbar') ?? true;

  void set(bool on) {
    state = on;
    ref.read(settingsStoreProvider).put('pageScrollbar', on);
  }
}

final pageScrollbarProvider = NotifierProvider<PageScrollbarNotifier, bool>(
  PageScrollbarNotifier.new,
);

/// Kaydırma çubuğu. Dikey ([Axis.vertical]): sağ kenarda; tutamağı
/// sürüklemek belgeyi kaydırır, çubuğa dokunmak o konuma atlar, sürüklerken
/// yanında "42 / 107" görünür. Yatay ([Axis.horizontal]): alt kenarda,
/// yalnızca sayfa yakınlaştırılıp ekrandan genişleyince görünür.
///
/// Görünen çubuk incedir; dokunma alanı [hitWidth] kalınlığındadır (akıllı
/// tahtada parmakla tutulabilsin).
class PageScrollbar extends StatefulWidget {
  const PageScrollbar({
    super.key,
    required this.scroller,
    this.axis = Axis.vertical,
  });

  final PageScroller scroller;
  final Axis axis;

  /// Dokunma alanının kalınlığı.
  static const double hitWidth = 24;

  /// Tutamağın en küçük uzunluğu.
  static const double minThumb = 40;

  @override
  State<PageScrollbar> createState() => _PageScrollbarState();
}

class _PageScrollbarState extends State<PageScrollbar> {
  bool _hovered = false;

  /// Sürükleme sürerken gösterilen konum (kaydırma gecikse de titremesin).
  double? _dragFraction;
  double _startFraction = 0;
  double _start = 0;

  bool get _vertical => widget.axis == Axis.vertical;

  double? get _fraction => _vertical
      ? widget.scroller.scrollFraction
      : widget.scroller.horizontalFraction;

  double get _visible => _vertical
      ? widget.scroller.visibleFraction
      : widget.scroller.horizontalVisibleFraction;

  void _scrollTo(double f) => _vertical
      ? widget.scroller.scrollToFraction(f)
      : widget.scroller.scrollToHorizontalFraction(f);

  double _thumbLength(double track) =>
      (track * _visible).clamp(PageScrollbar.minThumb, track / 2);

  void _jumpTo(double at, double track) {
    final thumb = _thumbLength(track);
    final travel = track - thumb;
    if (travel <= 0) return;
    final f = ((at - thumb / 2) / travel).clamp(0.0, 1.0);
    setState(() => _dragFraction = f);
    _scrollTo(f);
  }

  void _dragStart(double at, double track) {
    final f = _fraction ?? 0;
    final thumb = _thumbLength(track);
    final from = f * (track - thumb);
    if (at < from || at > from + thumb) {
      // Tutamağın dışından başlayan sürükleme: önce oraya atla.
      _jumpTo(at, track);
    } else {
      setState(() => _dragFraction = f);
    }
    _startFraction = _dragFraction!;
    _start = at;
  }

  void _dragUpdate(double at, double track) {
    final travel = track - _thumbLength(track);
    if (travel <= 0) return;
    final f = (_startFraction + (at - _start) / travel).clamp(0.0, 1.0);
    setState(() => _dragFraction = f);
    _scrollTo(f);
  }

  void _dragEnd() => setState(() => _dragFraction = null);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = AppLocalizations.of(context);
    final vertical = _vertical;
    return ListenableBuilder(
      listenable: widget.scroller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final s = widget.scroller;
          final fraction = _dragFraction ?? _fraction;
          if (fraction == null) return const SizedBox.shrink();
          final track = vertical ? constraints.maxHeight : constraints.maxWidth;
          final thumb = _thumbLength(track);
          final from = fraction * (track - thumb);
          final dragging = _dragFraction != null;
          final active = dragging || _hovered;
          final page = s.currentPage;
          final thickness = active ? 8.0 : 5.0;
          double main(Offset o) => vertical ? o.dy : o.dx;
          return Semantics(
            label: vertical ? l10n.pageScrollbar : l10n.pageScrollbarHorizontal,
            slider: true,
            value: vertical
                ? (page == null ? null : '${page + 1} / ${s.pageCount}')
                : '%${(fraction * 100).round()}',
            child: MouseRegion(
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: GestureDetector(
                key: ValueKey(
                  vertical ? 'page-scrollbar' : 'page-scrollbar-horizontal',
                ),
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  _jumpTo(main(d.localPosition), track);
                  _dragEnd();
                },
                onVerticalDragStart: vertical
                    ? (d) => _dragStart(d.localPosition.dy, track)
                    : null,
                onVerticalDragUpdate: vertical
                    ? (d) => _dragUpdate(d.localPosition.dy, track)
                    : null,
                onVerticalDragEnd: vertical ? (_) => _dragEnd() : null,
                onVerticalDragCancel: vertical ? _dragEnd : null,
                onHorizontalDragStart: vertical
                    ? null
                    : (d) => _dragStart(d.localPosition.dx, track),
                onHorizontalDragUpdate: vertical
                    ? null
                    : (d) => _dragUpdate(d.localPosition.dx, track),
                onHorizontalDragEnd: vertical ? null : (_) => _dragEnd(),
                onHorizontalDragCancel: vertical ? null : _dragEnd,
                child: SizedBox(
                  width: vertical ? PageScrollbar.hitWidth : track,
                  height: vertical ? track : PageScrollbar.hitWidth,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: vertical ? from : null,
                        right: vertical ? Space.s1 : null,
                        left: vertical ? null : from,
                        bottom: vertical ? null : Space.s1,
                        height: vertical ? thumb : null,
                        width: vertical ? null : thumb,
                        child: AnimatedContainer(
                          key: ValueKey(
                            vertical
                                ? 'page-scrollbar-thumb'
                                : 'page-scrollbar-horizontal-thumb',
                          ),
                          duration: Motion.fast,
                          curve: Motion.curve,
                          width: vertical ? thickness : null,
                          height: vertical ? null : thickness,
                          decoration: BoxDecoration(
                            color: active ? c.brand : c.lineStrong,
                            borderRadius: BorderRadius.circular(Radii.pill),
                          ),
                        ),
                      ),
                      if (vertical && dragging && page != null)
                        Positioned(
                          top: from + thumb / 2 - 14,
                          right: PageScrollbar.hitWidth + Space.s1,
                          child: Container(
                            key: const ValueKey('page-scrollbar-label'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.s3,
                              vertical: Space.s1,
                            ),
                            decoration: BoxDecoration(
                              color: c.ink.withValues(alpha: 0.82),
                              borderRadius: BorderRadius.circular(Radii.pill),
                            ),
                            child: Text(
                              '${page + 1} / ${s.pageCount}',
                              style: InkenText.numeric.copyWith(
                                color: c.surface,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
