import 'package:material_ui/material_ui.dart';

/// Curated 8 pastel & cozy ink brush colors for the Shared Doodle Pad.
const List<Color> kDoodlePaletteColors = [
  Color(0xFF4A2E35), // Warm Cocoa Ink
  Color(0xFFF0809D), // Strawberry Rose
  Color(0xFFD94A70), // Deep Berry
  Color(0xFFFF9B73), // Soft Peach
  Color(0xFFF5B841), // Honey Butter
  Color(0xFF68A878), // Matcha Sage
  Color(0xFF7CA8E6), // Sky Periwinkle
  Color(0xFFA88BE0), // Lavender Lilac
];

/// Warm creamy paper canvas fill used for both display and exported PNGs.
const Color kDoodleCanvasPaperColor = Color(0xFFFFFCFD);

enum DoodleBrushSize {
  fine(width: 3.5, label: 'S'),
  medium(width: 7.5, label: 'M'),
  thick(width: 14.0, label: 'L');

  const DoodleBrushSize({required this.width, required this.label});

  final double width;
  final String label;
}

enum DoodleDestination {
  sendToChat(
    label: 'Send to Chat',
    shouldPinToHome: false,
    shouldSendToChat: true,
  ),
  pinToHome(
    label: 'Pin to Home',
    shouldPinToHome: true,
    shouldSendToChat: false,
  ),
  both(
    label: 'Both',
    shouldPinToHome: true,
    shouldSendToChat: true,
  );

  const DoodleDestination({
    required this.label,
    required this.shouldPinToHome,
    required this.shouldSendToChat,
  });

  final String label;
  final bool shouldPinToHome;
  final bool shouldSendToChat;
}

@immutable
class CoupleDoodle {
  const CoupleDoodle({
    required this.id,
    required this.coupleId,
    required this.authorId,
    required this.imagePath,
    this.caption = '',
    this.pinnedToHome = false,
    this.partnerReaction,
    required this.createdAt,
  });

  static const int maxCaptionLength = 100;

  final String id;
  final String coupleId;
  final String authorId;
  final String imagePath;
  final String caption;
  final bool pinnedToHome;
  final String? partnerReaction;
  final DateTime createdAt;

  bool get hasCaption => caption.trim().isNotEmpty;
  bool get hasReaction =>
      partnerReaction != null && partnerReaction!.trim().isNotEmpty;
  bool isAuthoredBy(String? userId) => userId != null && authorId == userId;

  factory CoupleDoodle.fromJson(Map<String, dynamic> json) {
    final rawReaction = (json['partner_reaction'] as String?)?.trim();
    return CoupleDoodle(
      id: json['id'] as String,
      coupleId: json['couple_id'] as String,
      authorId: json['author_id'] as String,
      imagePath: (json['image_path'] as String? ?? '').trim(),
      caption: (json['caption'] as String? ?? '').trim(),
      pinnedToHome: (json['pinned_to_home'] as bool?) ?? false,
      partnerReaction: (rawReaction == null || rawReaction.isEmpty)
          ? null
          : rawReaction,
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
    );
  }

  CoupleDoodle copyWith({
    bool? pinnedToHome,
    String? partnerReaction,
    bool clearPartnerReaction = false,
  }) {
    return CoupleDoodle(
      id: id,
      coupleId: coupleId,
      authorId: authorId,
      imagePath: imagePath,
      caption: caption,
      pinnedToHome: pinnedToHome ?? this.pinnedToHome,
      partnerReaction: clearPartnerReaction
          ? null
          : (partnerReaction ?? this.partnerReaction),
      createdAt: createdAt,
    );
  }
}

@immutable
class DoodleStroke {
  const DoodleStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.isEraser = false,
  });

  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  final bool isEraser;

  DoodleStroke appendPoint(Offset point) {
    if (points.isNotEmpty && (points.last - point).distanceSquared < 1.5) {
      return this;
    }
    return DoodleStroke(
      points: [...points, point],
      color: color,
      strokeWidth: strokeWidth,
      isEraser: isEraser,
    );
  }
}

/// Pure, testable drawing state for [DoodlePadSheet].
@immutable
class DoodleCanvasState {
  const DoodleCanvasState({
    this.strokes = const [],
    this.activeStroke,
    this.selectedColor = const Color(0xFF4A2E35),
    this.brushSize = DoodleBrushSize.medium,
    this.isEraser = false,
  });

  final List<DoodleStroke> strokes;
  final DoodleStroke? activeStroke;
  final Color selectedColor;
  final DoodleBrushSize brushSize;
  final bool isEraser;

  bool get canUndo => strokes.isNotEmpty;
  bool get hasInk =>
      strokes.any((s) => !s.isEraser) ||
      (activeStroke != null && !activeStroke!.isEraser);
  bool get isEmpty => strokes.isEmpty && activeStroke == null;

  List<DoodleStroke> get allStrokes =>
      activeStroke == null ? strokes : [...strokes, activeStroke!];

  DoodleCanvasState startStroke(Offset point) {
    final effectiveWidth = isEraser ? brushSize.width * 1.9 : brushSize.width;
    return DoodleCanvasState(
      strokes: strokes,
      activeStroke: DoodleStroke(
        points: [point],
        color: isEraser ? kDoodleCanvasPaperColor : selectedColor,
        strokeWidth: effectiveWidth,
        isEraser: isEraser,
      ),
      selectedColor: selectedColor,
      brushSize: brushSize,
      isEraser: isEraser,
    );
  }

  DoodleCanvasState appendPoint(Offset point) {
    final active = activeStroke;
    if (active == null) return startStroke(point);
    return DoodleCanvasState(
      strokes: strokes,
      activeStroke: active.appendPoint(point),
      selectedColor: selectedColor,
      brushSize: brushSize,
      isEraser: isEraser,
    );
  }

  DoodleCanvasState endStroke() {
    final active = activeStroke;
    if (active == null) return this;
    return DoodleCanvasState(
      strokes: [...strokes, active],
      activeStroke: null,
      selectedColor: selectedColor,
      brushSize: brushSize,
      isEraser: isEraser,
    );
  }

  DoodleCanvasState undo() {
    if (strokes.isEmpty) return this;
    return DoodleCanvasState(
      strokes: strokes.sublist(0, strokes.length - 1),
      activeStroke: null,
      selectedColor: selectedColor,
      brushSize: brushSize,
      isEraser: isEraser,
    );
  }

  DoodleCanvasState clear() {
    if (strokes.isEmpty && activeStroke == null) return this;
    return DoodleCanvasState(
      strokes: const [],
      activeStroke: null,
      selectedColor: selectedColor,
      brushSize: brushSize,
      isEraser: isEraser,
    );
  }

  DoodleCanvasState selectColor(Color color) {
    return DoodleCanvasState(
      strokes: strokes,
      activeStroke: activeStroke,
      selectedColor: color,
      brushSize: brushSize,
      isEraser: false,
    );
  }

  DoodleCanvasState selectBrushSize(DoodleBrushSize size) {
    return DoodleCanvasState(
      strokes: strokes,
      activeStroke: activeStroke,
      selectedColor: selectedColor,
      brushSize: size,
      isEraser: isEraser,
    );
  }

  DoodleCanvasState setEraser(bool enabled) {
    return DoodleCanvasState(
      strokes: strokes,
      activeStroke: activeStroke,
      selectedColor: selectedColor,
      brushSize: brushSize,
      isEraser: enabled,
    );
  }
}

/// Pure Flutter `CustomPainter` rendering smoothed quadratic Bezier strokes
/// over a creamy pastel paper backdrop.
class DoodleCanvasPainter extends CustomPainter {
  const DoodleCanvasPainter({
    required this.strokes,
    this.paperColor = kDoodleCanvasPaperColor,
  });

  final List<DoodleStroke> strokes;
  final Color paperColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = paperColor,
    );

    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..color = stroke.isEraser ? paperColor : stroke.color
        ..strokeWidth = stroke.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true;

      if (stroke.points.length == 1) {
        canvas.drawCircle(
          stroke.points.first,
          stroke.strokeWidth / 2,
          Paint()
            ..color = paint.color
            ..style = PaintingStyle.fill
            ..isAntiAlias = true,
        );
        continue;
      }

      final path = Path()
        ..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (var i = 1; i < stroke.points.length - 1; i++) {
        final p0 = stroke.points[i];
        final p1 = stroke.points[i + 1];
        final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
        path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
      }
      final last = stroke.points.last;
      path.lineTo(last.dx, last.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant DoodleCanvasPainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.paperColor != paperColor;
  }
}
