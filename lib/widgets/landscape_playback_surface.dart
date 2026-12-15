import 'dart:math' as math;
import 'package:flutter/material.dart';

enum LandscapeCoverMode { standard, centered, duet, info }

/// Prepare under a transparent layer, then reveal after the cover starts moving.
/// One bounded clock; cancellation and reduced motion cannot leave stale timers.
class SideContentEntrance extends StatefulWidget {
  const SideContentEntrance({
    super.key,
    required this.visible,
    required this.delayed,
    required this.child,
  });
  final bool visible, delayed;
  final Widget child;
  @override
  State<SideContentEntrance> createState() => _SideContentEntranceState();
}

class _SideContentEntranceState extends State<SideContentEntrance>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final _reveal = _clock.drive(
    CurveTween(curve: const Interval(.38, 1, curve: Curves.easeOutCubic)),
  );
  bool _initialized = false;
  void _sync() {
    if (!widget.visible) {
      _clock.value = 0;
    } else if (!widget.delayed || MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
    } else {
      _clock.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized || MediaQuery.disableAnimationsOf(context)) {
      _initialized = true;
      _sync();
    }
  }

  @override
  void didUpdateWidget(covariant SideContentEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible ||
        oldWidget.delayed != widget.delayed) {
      _sync();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _reveal,
    child: widget.child,
    builder: (_, child) => IgnorePointer(
      ignoring: !widget.visible || _reveal.value < 1,
      child: ExcludeSemantics(
        excluding: !widget.visible || _reveal.value == 0,
        child: ExcludeFocus(
          excluding: !widget.visible || _reveal.value < 1,
          child: TickerMode(
            enabled: widget.visible && _reveal.value > 0,
            child: FadeTransition(
              opacity: _reveal,
              child: SlideTransition(
                position: _reveal.drive(
                  Tween(begin: const Offset(.035, 0), end: Offset.zero),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Retains one cover and one lyric subtree across the three presentations.
class LandscapePlaybackSurface extends StatefulWidget {
  const LandscapePlaybackSurface({
    super.key,
    required this.landscape,
    required this.mode,
    required this.showLyrics,
    this.expandedLyrics = true,
    this.information = const SizedBox.shrink(),
    this.onFullscreenLyrics,
    this.coverScale = 1,
    this.maxCoverSize = 520,
    required this.cover,
    required this.lyrics,
    required this.title,
    required this.artist,
    required this.onModeChanged,
  });
  final bool landscape, showLyrics;
  final bool expandedLyrics;
  final double coverScale, maxCoverSize;
  final LandscapeCoverMode mode;
  final Widget cover, lyrics, information;
  final VoidCallback? onFullscreenLyrics;
  final String title, artist;
  final ValueChanged<LandscapeCoverMode> onModeChanged;

  @override
  State<LandscapePlaybackSurface> createState() =>
      _LandscapePlaybackSurfaceState();
}

class _LandscapePlaybackSurfaceState extends State<LandscapePlaybackSurface> {
  double _drag = 0;
  final _coverKey = GlobalKey();
  final _lyricsKey = GlobalKey();
  Size? _viewport;
  bool? _landscape;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final resized =
          _viewport != box.biggest || _landscape != widget.landscape;
      _viewport = box.biggest;
      _landscape = widget.landscape;
      final stalePortrait =
          !widget.landscape && widget.mode != LandscapeCoverMode.standard;
      final cover = Offstage(
        offstage: stalePortrait && widget.showLyrics,
        child: KeyedSubtree(key: _coverKey, child: widget.cover),
      );
      final lyrics = Offstage(
        offstage: stalePortrait && !widget.showLyrics,
        child: KeyedSubtree(key: _lyricsKey, child: widget.lyrics),
      );
      final focused =
          widget.landscape && widget.mode != LandscapeCoverMode.standard;
      final duet = focused && widget.mode == LandscapeCoverMode.duet;
      final sideCover =
          duet || (focused && widget.mode == LandscapeCoverMode.info);
      final full = Offset.zero & box.biggest;
      final base = math.min(box.maxHeight, (box.maxWidth - 24) * .57);
      final size = math.min(base * .8, math.max(0.0, box.maxHeight - 72));
      final normalRect = widget.landscape
          ? Rect.fromLTWH(
              (box.maxWidth - 24) * .43 + 24,
              0,
              (box.maxWidth - 24) * .57,
              box.maxHeight,
            )
          : full;
      final coverRect = !focused
          ? normalRect
          : sideCover
          ? Rect.fromLTWH(0, 0, box.maxWidth * .43, box.maxHeight - 64)
          : Rect.fromLTWH(
              (box.maxWidth - size) / 2,
              (box.maxHeight - size - 64) / 2,
              size,
              size,
            );
      final paintedCoverSize = math.min(
        coverRect.shortestSide,
        math.min(coverRect.shortestSide, widget.maxCoverSize) *
            widget.coverScale,
      );
      final captionLeft =
          coverRect.left + (coverRect.width - paintedCoverSize) / 2;
      final lyricRect = duet
          ? Rect.fromLTWH(
              box.maxWidth * .46,
              0,
              box.maxWidth * .54,
              box.maxHeight,
            )
          : widget.landscape && !widget.expandedLyrics
          ? normalRect
          : full;
      Widget slot(String id, Rect target, Widget child) =>
          TweenAnimationBuilder<Rect?>(
            key: ValueKey(id),
            tween: RectTween(end: target),
            duration: resized || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 280),
            curve: Curves.easeInOutCubic,
            child: child,
            builder: (_, rect, child) => Positioned.fromRect(
              rect: rect!,
              child: ClipRect(
                child: OverflowBox(
                  minWidth: target.width,
                  maxWidth: target.width,
                  minHeight: target.height,
                  maxHeight: target.height,
                  child: id == 'landscape-cover-slot'
                      ? Transform.scale(
                          scale: target.shortestSide <= 0
                              ? 1
                              : rect.shortestSide / target.shortestSide,
                          child: child,
                        )
                      : child,
                ),
              ),
            ),
          );
      return Stack(
        fit: StackFit.expand,
        children: [
          slot(
            'landscape-cover-slot',
            coverRect,
            IgnorePointer(
              ignoring: widget.showLyrics && !focused,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: !focused
                    ? null
                    : () {
                        if (widget.mode == LandscapeCoverMode.centered) {
                          widget.onModeChanged(LandscapeCoverMode.info);
                        } else if (widget.mode == LandscapeCoverMode.info) {
                          widget.onModeChanged(LandscapeCoverMode.centered);
                        }
                      },
                onHorizontalDragStart:
                    !widget.landscape || (widget.showLyrics && !focused)
                    ? null
                    : (_) => _drag = 0,
                onHorizontalDragUpdate:
                    !widget.landscape || (widget.showLyrics && !focused)
                    ? null
                    : (d) => _drag += d.delta.dx,
                onHorizontalDragEnd:
                    !widget.landscape || (widget.showLyrics && !focused)
                    ? null
                    : (details) {
                        final speed = details.primaryVelocity ?? 0;
                        final v = _drag.abs() >= 40 ? _drag.sign * 200 : speed;
                        if (v < -180 &&
                            widget.mode == LandscapeCoverMode.standard) {
                          widget.onModeChanged(LandscapeCoverMode.centered);
                        } else if (v < -180 &&
                            (widget.mode == LandscapeCoverMode.centered ||
                                widget.mode == LandscapeCoverMode.info)) {
                          widget.onModeChanged(LandscapeCoverMode.duet);
                        } else if (v > 180 &&
                            (widget.mode == LandscapeCoverMode.duet ||
                                widget.mode == LandscapeCoverMode.info)) {
                          widget.onModeChanged(LandscapeCoverMode.centered);
                        } else if (v > 180 &&
                            widget.mode == LandscapeCoverMode.centered) {
                          widget.onModeChanged(LandscapeCoverMode.standard);
                        }
                      },
                child: cover,
              ),
            ),
          ),
          slot(
            'landscape-lyrics-slot',
            lyricRect,
            IgnorePointer(
              ignoring: !widget.showLyrics && !duet,
              child: SideContentEntrance(
                visible: widget.showLyrics || duet,
                delayed: duet,
                child: Opacity(
                  opacity: widget.showLyrics || duet ? 1 : 0,
                  child: ExcludeSemantics(
                    excluding: !widget.showLyrics && !duet,
                    child: lyrics,
                  ),
                ),
              ),
            ),
          ),
          if (focused && widget.mode == LandscapeCoverMode.info)
            Positioned(
              left: box.maxWidth * .46,
              top: 0,
              right: 0,
              bottom: 0,
              child: SideContentEntrance(
                visible: true,
                delayed: true,
                child: widget.information,
              ),
            ),
          slot(
            'landscape-caption-slot',
            Rect.fromLTWH(
              captionLeft,
              coverRect.top + (coverRect.height + paintedCoverSize) / 2 + 4,
              paintedCoverSize,
              60,
            ),
            Opacity(
              opacity: focused ? 1 : 0,
              child: IgnorePointer(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        widget.artist,
                        style: Theme.of(context).textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}
