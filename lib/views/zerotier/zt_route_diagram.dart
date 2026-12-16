import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:fl_clash/views/zerotier/zt_route_mode.dart';
import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:flutter/material.dart';

class ZtRouteDiagram extends StatefulWidget {
  final ZtRouteMode mode;
  final bool large;
  final bool animate;

  const ZtRouteDiagram({
    super.key,
    required this.mode,
    this.large = false,
    this.animate = false,
  });

  @override
  State<ZtRouteDiagram> createState() => _ZtRouteDiagramState();
}

class _ZtRouteDiagramState extends State<ZtRouteDiagram>
    with SingleTickerProviderStateMixin {
  static const double _staticProgress = 0.35;

  late final AnimationController _controller;
  bool _reduceMotion = false;
  bool _tickerEnabled = true;
  bool _animating = false;
  _ZtDiagramLayout? _layout;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _tickerEnabled = TickerMode.of(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(ZtRouteDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode ||
        oldWidget.large != widget.large ||
        oldWidget.animate != widget.animate) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final shouldAnimate = widget.animate && !_reduceMotion && _tickerEnabled;
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
    _animating = shouldAnimate;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  _ZtDiagramLayout _resolveLayout({
    required Size size,
    required ColorScheme colorScheme,
    required TextDirection textDirection,
  }) {
    final cached = _layout;
    if (cached != null &&
        cached.mode == widget.mode &&
        cached.size == size &&
        cached.large == widget.large &&
        cached.colorScheme == colorScheme &&
        cached.textDirection == textDirection) {
      return cached;
    }
    final layout = _ZtDiagramLayout.build(
      mode: widget.mode,
      size: size,
      large: widget.large,
      colorScheme: colorScheme,
      textDirection: textDirection,
    );
    _layout = layout;
    return layout;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textDirection = Directionality.of(context);
    final height = widget.large ? 196.0 : 112.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 280.0;
        final layout = _resolveLayout(
          size: Size(width, height),
          colorScheme: colorScheme,
          textDirection: textDirection,
        );
        return RepaintBoundary(
          child: SizedBox(
            width: width,
            height: height,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return CustomPaint(
                  painter: _ZtRouteDiagramPainter(
                    layout: layout,
                    progress: _animating
                        ? _controller.value
                        : _staticProgress,
                  ),
                  willChange: _animating,
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _ZtDiagramLayout {
  final ZtRouteMode mode;
  final Size size;
  final bool large;
  final ColorScheme colorScheme;
  final TextDirection textDirection;
  final List<_ZtDiagramLinkLayout> links;
  final List<_ZtDiagramNodeLayout> nodes;

  const _ZtDiagramLayout({
    required this.mode,
    required this.size,
    required this.large,
    required this.colorScheme,
    required this.textDirection,
    required this.links,
    required this.nodes,
  });

  static const Map<ZtDiagramNode, Offset> _normalizedCenters = {
    ZtDiagramNode.phone: Offset(0.12, 0.5),
    ZtDiagramNode.clash: Offset(0.43, 0.27),
    ZtDiagramNode.zerotier: Offset(0.43, 0.73),
    ZtDiagramNode.internet: Offset(0.87, 0.27),
    ZtDiagramNode.intranet: Offset(0.87, 0.73),
  };

  static const Map<ZtDiagramNode, String> _nodeLabels = {
    ZtDiagramNode.phone: ZtStrings.diagramNodePhone,
    ZtDiagramNode.clash: ZtStrings.diagramNodeClash,
    ZtDiagramNode.zerotier: ZtStrings.diagramNodeZeroTier,
    ZtDiagramNode.internet: ZtStrings.diagramNodeInternet,
    ZtDiagramNode.intranet: ZtStrings.diagramNodeIntranet,
  };

  static Offset _centerOf(ZtDiagramNode node, Size size) {
    final normalized = _normalizedCenters[node]!;
    return Offset(normalized.dx * size.width, normalized.dy * size.height);
  }

  static Color _accentOf(ZtDiagramNode node, ColorScheme colorScheme) {
    switch (node) {
      case ZtDiagramNode.clash:
        return colorScheme.primary;
      case ZtDiagramNode.zerotier:
        return colorScheme.tertiary;
      case ZtDiagramNode.phone:
      case ZtDiagramNode.internet:
      case ZtDiagramNode.intranet:
        return colorScheme.secondary;
    }
  }

  static Color _linkColorOf(ZtDiagramLink link, ColorScheme colorScheme) {
    if (link.from == ZtDiagramNode.zerotier ||
        link.to == ZtDiagramNode.zerotier) {
      return colorScheme.tertiary;
    }
    return colorScheme.primary;
  }

  static Path _buildLinkPath(Offset start, Offset end) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final path = Path()..moveTo(start.dx, start.dy);
    if (dx.abs() < 1) {
      final controlOffset = math.max(dy.abs() * 0.18, 12.0);
      path.cubicTo(
        start.dx - controlOffset,
        start.dy + dy * 0.35,
        end.dx + controlOffset,
        end.dy - dy * 0.35,
        end.dx,
        end.dy,
      );
      return path;
    }
    path.cubicTo(
      start.dx + dx * 0.45,
      start.dy,
      end.dx - dx * 0.45,
      end.dy,
      end.dx,
      end.dy,
    );
    return path;
  }

  static List<Path> _buildDashSegments(
    List<PathMetric> metrics, {
    required double dash,
    required double gap,
  }) {
    final segments = <Path>[];
    for (final metric in metrics) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        segments.add(metric.extractPath(distance, next));
        distance += dash + gap;
      }
    }
    return List<Path>.unmodifiable(segments);
  }

  static _ZtDiagramLayout build({
    required ZtRouteMode mode,
    required Size size,
    required bool large,
    required ColorScheme colorScheme,
    required TextDirection textDirection,
  }) {
    final diagramLinks = buildZtDiagramLinks(mode);
    final activeNodes = activeZtDiagramNodes(mode);
    final baseStrokeWidth = large ? 2.4 : 1.7;
    final linkLayouts = <_ZtDiagramLinkLayout>[];

    for (final link in diagramLinks) {
      final path = _buildLinkPath(
        _centerOf(link.from, size),
        _centerOf(link.to, size),
      );
      final metrics = path.computeMetrics().toList(growable: false);
      if (link.kind == ZtDiagramLinkKind.inactive) {
        final inactivePaint = Paint()
          ..color = colorScheme.outline.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = baseStrokeWidth * 0.75
          ..strokeCap = StrokeCap.round;
        linkLayouts.add(
          _ZtDiagramLinkLayout(
            path: path,
            linePaths: _buildDashSegments(
              metrics,
              dash: large ? 6 : 4,
              gap: large ? 5 : 4,
            ),
            metrics: metrics,
            linePaint: inactivePaint,
            glowPaint: null,
            dotPaint: null,
            dotRadius: 0,
            dotCount: 0,
          ),
        );
        continue;
      }
      final color = _linkColorOf(link, colorScheme);
      final isSecondary = link.kind == ZtDiagramLinkKind.secondary;
      final glowPaint = Paint()
        ..color = color.withValues(alpha: isSecondary ? 0.08 : 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseStrokeWidth * 2.8
        ..strokeCap = StrokeCap.round;
      final corePaint = Paint()
        ..color = color.withValues(alpha: isSecondary ? 0.55 : 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseStrokeWidth
        ..strokeCap = StrokeCap.round;
      final isDashed = link.dashed || isSecondary;
      linkLayouts.add(
        _ZtDiagramLinkLayout(
          path: path,
          linePaths: isDashed
              ? _buildDashSegments(
                  metrics,
                  dash: large ? 7 : 5,
                  gap: large ? 5 : 4,
                )
              : List<Path>.unmodifiable([path]),
          metrics: metrics,
          linePaint: corePaint,
          glowPaint: glowPaint,
          dotPaint: Paint()
            ..color = color
            ..style = PaintingStyle.fill,
          dotRadius: large ? 3.2 : 2.4,
          dotCount: isSecondary ? 2 : 3,
        ),
      );
    }

    final fontSize = large ? 13.0 : (size.width < 250 ? 9.5 : 10.5);
    final horizontalPadding = large ? 10.0 : 7.0;
    final verticalPadding = large ? 6.0 : 4.0;
    final cornerRadius = large ? 11.0 : 8.0;
    final nodeLayouts = <_ZtDiagramNodeLayout>[];
    for (final node in ZtDiagramNode.values) {
      final isActive = activeNodes.contains(node);
      final accent = _accentOf(node, colorScheme);
      final label = _nodeLabels[node]!;
      final textColor = isActive
          ? colorScheme.onSurface
          : colorScheme.onSurfaceVariant.withValues(alpha: 0.6);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: textColor,
            fontSize: fontSize,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        textDirection: textDirection,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
      )..layout();
      final width = textPainter.width + horizontalPadding * 2;
      final height = textPainter.height + verticalPadding * 2;
      final rawCenter = _centerOf(node, size);
      final minX = width / 2 + 2;
      final maxX = math.max(minX, size.width - width / 2 - 2);
      final minY = height / 2 + 2;
      final maxY = math.max(minY, size.height - height / 2 - 2);
      final center = Offset(
        rawCenter.dx.clamp(minX, maxX).toDouble(),
        rawCenter.dy.clamp(minY, maxY).toDouble(),
      );
      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: width, height: height),
        Radius.circular(cornerRadius),
      );
      final fillPaint = Paint()
        ..color = (isActive
            ? accent.withValues(alpha: 0.15)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55));
      final borderPaint = Paint()
        ..color = (isActive
            ? accent.withValues(alpha: 0.8)
            : colorScheme.outlineVariant)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 1.4 : 1;
      nodeLayouts.add(
        _ZtDiagramNodeLayout(
          rrect: rrect,
          textPainter: textPainter,
          textOffset: Offset(
            center.dx - textPainter.width / 2,
            center.dy - textPainter.height / 2,
          ),
          fillPaint: fillPaint,
          borderPaint: borderPaint,
        ),
      );
    }

    return _ZtDiagramLayout(
      mode: mode,
      size: size,
      large: large,
      colorScheme: colorScheme,
      textDirection: textDirection,
      links: List<_ZtDiagramLinkLayout>.unmodifiable(linkLayouts),
      nodes: List<_ZtDiagramNodeLayout>.unmodifiable(nodeLayouts),
    );
  }
}

class _ZtDiagramLinkLayout {
  final Path path;
  final List<Path> linePaths;
  final List<PathMetric> metrics;
  final Paint linePaint;
  final Paint? glowPaint;
  final Paint? dotPaint;
  final double dotRadius;
  final int dotCount;

  const _ZtDiagramLinkLayout({
    required this.path,
    required this.linePaths,
    required this.metrics,
    required this.linePaint,
    required this.glowPaint,
    required this.dotPaint,
    required this.dotRadius,
    required this.dotCount,
  });
}

class _ZtDiagramNodeLayout {
  final RRect rrect;
  final TextPainter textPainter;
  final Offset textOffset;
  final Paint fillPaint;
  final Paint borderPaint;

  const _ZtDiagramNodeLayout({
    required this.rrect,
    required this.textPainter,
    required this.textOffset,
    required this.fillPaint,
    required this.borderPaint,
  });
}

class _ZtRouteDiagramPainter extends CustomPainter {
  final _ZtDiagramLayout layout;
  final double progress;

  const _ZtRouteDiagramPainter({
    required this.layout,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final link in layout.links) {
      final glowPaint = link.glowPaint;
      if (glowPaint != null) {
        canvas.drawPath(link.path, glowPaint);
      }
      for (final segment in link.linePaths) {
        canvas.drawPath(segment, link.linePaint);
      }
      final dotPaint = link.dotPaint;
      if (dotPaint != null) {
        for (final metric in link.metrics) {
          if (metric.length <= 0) {
            continue;
          }
          for (var index = 0; index < link.dotCount; index++) {
            final fraction = (progress + index / link.dotCount) % 1.0;
            final tangent = metric.getTangentForOffset(
              metric.length * fraction,
            );
            if (tangent == null) {
              continue;
            }
            canvas.drawCircle(tangent.position, link.dotRadius, dotPaint);
          }
        }
      }
    }
    for (final node in layout.nodes) {
      canvas.drawRRect(node.rrect, node.fillPaint);
      canvas.drawRRect(node.rrect, node.borderPaint);
      node.textPainter.paint(canvas, node.textOffset);
    }
  }

  @override
  bool shouldRepaint(covariant _ZtRouteDiagramPainter oldDelegate) {
    return oldDelegate.layout != layout || oldDelegate.progress != progress;
  }
}
