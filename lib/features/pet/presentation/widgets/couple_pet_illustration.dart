import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/theme/strawberry_milk_theme.dart';
import '../../domain/pet_models.dart';

class CouplePetIllustration extends StatelessWidget {
  const CouplePetIllustration({
    super.key,
    required this.species,
    required this.stage,
    this.accessory,
    this.sleepy = false,
    this.size = 112,
    this.animate = true,
    this.reaction,
  });

  final PetSpecies species;
  final PetStage stage;
  final PetAccessory? accessory;
  final bool sleepy;
  final double size;
  final bool animate;
  final (int, PetCareAction)? reaction;

  @override
  Widget build(BuildContext context) {
    final art = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _CouplePetPainter(
          species,
          stage,
          accessory,
          sleepy,
          context.dearlyPalette,
        ),
      ),
    );
    return Semantics(
      label: [
        species.label,
        stage.label,
        if (sleepy) 'Sleepy',
        if (accessory != null) accessory!.label,
      ].join(', '),
      child: SizedBox.square(
        dimension: size,
        child: animate && !context.reduceMotion
            ? _PetMotion(reaction: reaction, child: art)
            : art,
      ),
    );
  }
}

/// Only transform the cached vector layer. Cached ListView children can still
/// be mounted outside the viewport, even when their route is current.
class _PetMotion extends StatefulWidget {
  const _PetMotion({required this.child, required this.reaction});
  final Widget child;
  final (int, PetCareAction)? reaction;

  @override
  State<_PetMotion> createState() => _PetMotionState();
}

class _PetMotionState extends State<_PetMotion> with TickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  );
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final _motion = Listenable.merge([_breath, _burst]);
  ScrollPosition? _position;
  bool _active = false;
  bool _scheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _active =
        Visibility.of(context) &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    final position = Scrollable.maybeOf(context)?.position;
    if (_position != position) {
      _position?.removeListener(_checkVisibility);
      _position = position?..addListener(_checkVisibility);
    }
    _checkVisibility();
  }

  void _checkVisibility() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox;
      final viewport = RenderAbstractViewport.maybeOf(box);
      final visible =
          _active &&
          box.attached &&
          box.hasSize &&
          (viewport == null ||
              viewport.paintBounds.overlaps(
                MatrixUtils.transformRect(
                  box.getTransformTo(viewport),
                  box.paintBounds,
                ),
              ));
      if (visible && !_breath.isAnimating) {
        _breath.repeat(reverse: true);
      } else if (!visible) {
        _breath.stop();
        if (_burst.isAnimating) _burst.reset();
      }
    });
  }

  @override
  void didUpdateWidget(_PetMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_active &&
        _breath.isAnimating &&
        widget.reaction != null &&
        widget.reaction != oldWidget.reaction) {
      _burst.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_checkVisibility);
    _breath.dispose();
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.reaction?.$2;
    final p = context.dearlyPalette;
    return AnimatedBuilder(
      animation: _motion,
      child: widget.child,
      builder: (context, child) {
        final inhale = Curves.easeInOut.transform(_breath.value);
        final t = _burst.value;
        final hop = math.sin(t * math.pi * 3) * (1 - t);
        final jump = switch (action) {
          PetCareAction.play => 15.0,
          PetCareAction.tuckIn => 2.0,
          _ => 7.0,
        };
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Transform.translate(
              offset: Offset(0, -hop * jump),
              child: Transform.scale(
                alignment: Alignment.bottomCenter,
                scaleX: 1 + inhale * .008 - hop * .035,
                scaleY: 1 + inhale * .025 + hop * .07,
                child: child,
              ),
            ),
            if (t > 0 && t < 1)
              for (final side in [-1, 1])
                Align(
                  alignment: Alignment(side * (.84 + .25 * t), -.12 - t * .94),
                  child: Opacity(
                    opacity: math.sin(math.pi * t),
                    child: Transform.scale(
                      scale: Curves.easeOutBack.transform((t * 3).clamp(0, 1)),
                      child: action == PetCareAction.tuckIn
                          ? Text(
                              side < 0 ? 'z' : 'Zzz',
                              style: TextStyle(
                                color: p.emphasis,
                                fontWeight: FontWeight.w900,
                              ),
                            )
                          : Icon(
                              switch (action) {
                                PetCareAction.cuddle => Icons.favorite_rounded,
                                PetCareAction.play =>
                                  Icons.auto_awesome_rounded,
                                _ =>
                                  side < 0
                                      ? Icons.favorite_rounded
                                      : Icons.auto_awesome_rounded,
                              },
                              size: side < 0 ? 22 : 28,
                              color: p.primaryDeep,
                            ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

class _CouplePetPainter extends CustomPainter {
  _CouplePetPainter(
    this.species,
    this.stage,
    this.accessory,
    this.sleepy,
    this.palette,
  );
  final PetSpecies species;
  final PetStage stage;
  final PetAccessory? accessory;
  final bool sleepy;
  final DearlyPalette palette;

  static const ink = StrawberryMilkColors.warmCocoa;
  static const cream = StrawberryMilkColors.creamyWhite;
  static const rose = StrawberryMilkColors.strawberryPrimary;
  static const berry = StrawberryMilkColors.strawberryDeep;
  Color get fur => species.bodyColor;
  Color get accent => species.earInnerColor;
  final _fill = Paint();
  final _pen = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shape(Canvas c, Path path, Color color, [double stroke = 3]) {
    c.drawPath(path, _fill..color = color);
    if (stroke > 0) c.drawPath(path, _pen..strokeWidth = stroke);
  }

  void _oval(
    Canvas c,
    double x,
    double y,
    double rx,
    double ry,
    Color color, [
    double stroke = 0,
  ]) {
    final rect = Rect.fromCenter(
      center: Offset(x, y),
      width: rx * 2,
      height: ry * 2,
    );
    c.drawOval(rect, _fill..color = color);
    if (stroke > 0) c.drawOval(rect, _pen..strokeWidth = stroke);
  }

  // Design space is 160 by 160. The origin sits between the ears.
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 160, size.height / 160);
    c.translate(80, 0);
    _oval(c, 0, 143, 56, 8, palette.primary.withValues(alpha: .22));
    if (stage == PetStage.egg) {
      _egg(c);
    } else {
      final grown = stage == PetStage.companion;
      if (!grown) {
        c.translate(0, 17);
        c.scale(.89);
      } else {
        _star(c, -61, 35, 8);
        _star(c, 64, 28, 5);
        _tail(c);
      }
      _oval(c, 0, 116, 39, 29, fur, 3);
      _oval(c, 0, 124, 24, 18, cream);
      for (final side in [-1, 1]) {
        c.save();
        c.scale(side.toDouble(), 1);
        _oval(c, 31, 136, 14, 10, fur, 3);
        _oval(c, 31, 138, 6, 3.5, accent);
        _oval(c, 23, 117, 9, 12, fur, 2.6);
        c.restore();
      }
      if (!grown) c.translate(0, 7);
      _head(c);
      if (accessory == PetAccessory.scarf) _scarf(c);
      _hat(c);
    }
    c.restore();
  }

  void _star(Canvas c, double x, double y, double r) {
    _shape(
      c,
      Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x + 1, y - 1, x + r, y)
        ..quadraticBezierTo(x + 1, y + 1, x, y + r)
        ..quadraticBezierTo(x - 1, y + 1, x - r, y)
        ..quadraticBezierTo(x - 1, y - 1, x, y - r),
      palette.primaryDeep,
      0,
    );
  }

  void _tail(Canvas c) {
    switch (species) {
      case PetSpecies.peachCat:
      case PetSpecies.lavenderPuppy:
        _shape(
          c,
          Path()
            ..moveTo(31, 122)
            ..cubicTo(64, 128, 46, 96, 64, 99)
            ..cubicTo(83, 102, 67, 146, 32, 136)
            ..close(),
          species == PetSpecies.peachCat ? fur : accent,
        );
        _oval(c, 64, 107, 5, 5, cream);
      case PetSpecies.mochiBunny:
      case PetSpecies.matchaBear:
        _oval(c, 42, 120, 13, 13, cream, 3);
    }
  }

  void _egg(Canvas c) {
    _shape(
      c,
      Path()
        ..moveTo(0, 24)
        ..cubicTo(44, 24, 82, 146, 0, 146)
        ..cubicTo(-82, 146, -44, 24, 0, 24),
      fur,
    );
    _oval(c, -16, 49, 6, 9, cream);
    _oval(c, 14, 54, 6, 5, accent);
    _oval(c, 24, 60, 3, 3, accent);
    c.save();
    c.translate(0, 23);
    c.scale(.73);
    _face(c);
    c.restore();
    _shape(
      c,
      Path()
        ..moveTo(-45, 96)
        ..lineTo(-28, 107)
        ..lineTo(-15, 94)
        ..lineTo(0, 108)
        ..lineTo(18, 95)
        ..lineTo(30, 106)
        ..lineTo(45, 96)
        ..cubicTo(50, 163, -50, 163, -45, 96)
        ..close(),
      cream,
    );
    _oval(c, -22, 119, 6, 6, accent);
    _oval(c, 16, 126, 8, 7, fur);
    _oval(c, 28, 116, 4, 4, accent);
    if (accessory == PetAccessory.scarf) {
      c.save();
      c.scale(.94);
      _scarf(c);
      c.restore();
    }
    c.translate(0, -14);
    _hat(c);
  }

  void _head(Canvas c) {
    for (final side in [-1, 1]) {
      c.save();
      c.scale(side.toDouble(), 1);
      switch (species) {
        case PetSpecies.peachCat:
          _shape(
            c,
            Path()
              ..moveTo(11, 44)
              ..quadraticBezierTo(43, 5, 46, 29)
              ..lineTo(50, 66)
              ..close(),
            fur,
          );
          _shape(
            c,
            Path()
              ..moveTo(24, 43)
              ..lineTo(39, 30)
              ..lineTo(42, 55)
              ..close(),
            accent,
            0,
          );
        case PetSpecies.mochiBunny:
          c.translate(24, 33);
          c.rotate(side < 0 ? -.06 : .27);
          _oval(c, 0, 0, 13, 27, fur, 3);
          _oval(c, 0, 1, 7, 19, accent);
        case PetSpecies.matchaBear:
          _oval(c, 40, 45, 18, 18, fur, 3);
          _oval(c, 40, 45, 10, 10, accent);
        case PetSpecies.lavenderPuppy:
          _shape(
            c,
            Path()
              ..moveTo(30, 43)
              ..cubicTo(62, 27, 83, 106, 53, 99)
              ..quadraticBezierTo(39, 95, 30, 43),
            accent,
          );
      }
      c.restore();
    }
    _shape(
      c,
      Path()
        ..moveTo(0, 38)
        ..cubicTo(38, 38, 46, 49, 53, 76)
        ..cubicTo(60, 106, 32, 113, 0, 113)
        ..cubicTo(-32, 113, -60, 106, -53, 76)
        ..cubicTo(-46, 49, -38, 38, 0, 38),
      fur,
    );
    if (species == PetSpecies.peachCat) {
      for (final x in [-10.0, 0.0, 10.0]) {
        _oval(c, x, 48, 3.5, x == 0 ? 8 : 6, accent);
      }
    } else if (species == PetSpecies.lavenderPuppy) {
      _oval(c, -21, 72, 16, 20, accent);
    } else {
      _oval(c, -16, 47, 8, 3, cream);
    }
    _face(c);
  }

  void _face(Canvas c) {
    final puppy = species == PetSpecies.lavenderPuppy;
    final bear = species == PetSpecies.matchaBear;
    if (puppy || bear) _oval(c, 0, 89, 17, 13, cream);
    for (final side in [-1, 1]) {
      c.save();
      c.scale(side.toDouble(), 1);
      _oval(c, 33, 89, 10, 5.5, rose.withValues(alpha: .66));
      _oval(c, 30, 88, 2, 1.4, cream);
      if (sleepy) {
        c.drawPath(
          Path()
            ..moveTo(13, 75)
            ..quadraticBezierTo(21, 84, 29, 74),
          _pen..strokeWidth = 3.4,
        );
      } else {
        _oval(c, 21, 76, 6.7, 8.5, ink);
        _oval(c, 19, 73, 2.8, 2.8, cream);
        _oval(c, 23, 79, 1.3, 1.3, cream);
      }
      if (species == PetSpecies.peachCat) {
        c.drawPath(
          Path()
            ..moveTo(46, 85)
            ..lineTo(59, 82)
            ..moveTo(46, 91)
            ..lineTo(58, 95),
          _pen..strokeWidth = 2.2,
        );
      }
      c.restore();
    }
    _oval(c, 0, 84, bear || puppy ? 5.5 : 3.8, 3.2, ink);
    if (sleepy) {
      _oval(c, 0, 93, 3, 3.6, ink);
    } else {
      if (puppy) _oval(c, 0, 95, 5, 6, rose, 2);
      c.drawPath(
        Path()
          ..moveTo(-9, 90)
          ..quadraticBezierTo(-5, 97, 0, 89)
          ..quadraticBezierTo(5, 97, 9, 90),
        _pen..strokeWidth = 2.6,
      );
    }
  }

  void _scarf(Canvas c) {
    c.save();
    c.translate(0, 113);
    _shape(
      c,
      Path()
        ..moveTo(10, 1)
        ..lineTo(24, 0)
        ..lineTo(36, 23)
        ..lineTo(21, 27)
        ..close(),
      berry,
      2.5,
    );
    c.drawLine(
      const Offset(21, 21),
      const Offset(31, 18),
      Paint()
        ..color = cream
        ..strokeWidth = 3,
    );
    _shape(
      c,
      Path()
        ..moveTo(-37, -9)
        ..quadraticBezierTo(0, 3, 37, -9)
        ..quadraticBezierTo(46, 0, 35, 5)
        ..quadraticBezierTo(0, 16, -35, 5)
        ..quadraticBezierTo(-46, 0, -37, -9),
      rose,
    );
    _oval(c, 19, 1, 8, 7, berry, 2);
    c.restore();
  }

  void _hat(Canvas c) {
    switch (accessory) {
      case PetAccessory.ribbon:
        c.translate(26, 44);
        c.rotate(.35);
        for (final side in [-1.0, 1.0]) {
          c.save();
          c.scale(side, 1);
          _shape(
            c,
            Path()
              ..moveTo(0, 0)
              ..cubicTo(22, -22, 22, 22, 0, 0),
            rose,
            2.5,
          );
          c.drawLine(
            const Offset(4, 0),
            const Offset(10, 0),
            _pen..strokeWidth = 2,
          );
          c.restore();
        }
        _oval(c, 0, 0, 5, 5, berry, 2.5);
      case PetAccessory.sprout:
        c.drawPath(
          Path()
            ..moveTo(0, 39)
            ..quadraticBezierTo(-4, 28, 3, 20),
          _pen..strokeWidth = 3,
        );
        _shape(
          c,
          Path()
            ..moveTo(-1, 27)
            ..quadraticBezierTo(-18, 30, -21, 15)
            ..quadraticBezierTo(-5, 13, -1, 27),
          DearlyPalette.matchaCream.primary,
          2.5,
        );
        _shape(
          c,
          Path()
            ..moveTo(0, 23)
            ..quadraticBezierTo(3, 6, 20, 7)
            ..quadraticBezierTo(20, 22, 0, 23),
          DearlyPalette.matchaCream.primaryDeep,
          2.5,
        );
      case PetAccessory.beret:
        c.translate(-7, 34);
        c.rotate(-.2);
        _oval(c, 0, -14, 4, 6, berry, 2);
        _shape(
          c,
          Path()
            ..moveTo(-25, 7)
            ..cubicTo(-44, -24, 46, -16, 25, 7)
            ..close(),
          berry,
        );
        _oval(c, 0, 7, 26, 5, rose, 2.5);
        _oval(c, 14, -3, 5, 2, cream);
      case PetAccessory.scarf:
      case null:
        break;
    }
  }

  @override
  bool shouldRepaint(_CouplePetPainter old) =>
      old.species != species ||
      old.stage != stage ||
      old.accessory != accessory ||
      old.sleepy != sleepy ||
      old.palette != palette;
}
