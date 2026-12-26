import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/theme/strawberry_milk_theme.dart';
import '../../../../core/widgets/companion_art.dart';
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
          context.reduceMotion,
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
            ? RepaintBoundary(
                child: _PetMotion(reaction: reaction, stage: stage, child: art),
              )
            : art,
      ),
    );
  }
}

/// Only transform the cached vector layer. Cached ListView children can still
/// be mounted outside the viewport, even when their route is current.
class _PetMotion extends StatefulWidget {
  const _PetMotion({
    required this.child,
    required this.reaction,
    required this.stage,
  });
  final PetStage stage;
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
      if (visible && context.ultraMotion && !_breath.isAnimating) {
        _breath.repeat(reverse: true);
      } else if (!visible || !context.ultraMotion) {
        if (!_breath.isDismissed || _breath.isAnimating) _breath.reset();
        if (!visible && _burst.isAnimating) _burst.reset();
      }
    });
  }

  @override
  void didUpdateWidget(_PetMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_active &&
        widget.reaction != null &&
        widget.reaction != oldWidget.reaction) {
      _burst.duration = Duration(milliseconds: context.ultraMotion ? 850 : 520);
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
        final hop = -math.sin(t * math.pi * 3) * (1 - t);
        final blush = math.sin(t * math.pi);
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
                scaleX: 1 + inhale * .008 - hop * .075,
                scaleY: 1 + inhale * .025 + hop * .12,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    child!,
                    if (t > 0 && t < 1 && widget.stage != PetStage.egg)
                      for (final side in [-1, 1])
                        Align(
                          alignment: Alignment(
                            side * (widget.stage == PetStage.baby ? .42 : .49),
                            widget.stage == PetStage.baby ? .27 : .12,
                          ),
                          child: Opacity(
                            opacity: blush * .64,
                            child: RepaintBoundary(
                              child: DecoratedBox(
                                decoration: const BoxDecoration(
                                  color: StrawberryMilkColors.strawberryPrimary,
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(10),
                                  ),
                                ),
                                child: const SizedBox(width: 16, height: 7),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            if (t > 0 && t < 1)
              for (final side in [-1, 1])
                Align(
                  alignment: Alignment(side * .9, -.1),
                  child: Transform.translate(
                    offset: Offset(side * 12 * t, -54 * t),
                    child: Opacity(
                      opacity: blush,
                      child: Transform.scale(
                        scale: Curves.easeOutBack.transform(
                          (t * 3).clamp(0, 1),
                        ),
                        child: RepaintBoundary(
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
                                    PetCareAction.cuddle =>
                                      Icons.favorite_rounded,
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
    this.flat,
  );
  final PetSpecies species;
  final PetStage stage;
  final PetAccessory? accessory;
  final bool sleepy;
  final DearlyPalette palette;
  final bool flat;
  late CompanionArt _art;

  static const ink = StrawberryMilkColors.warmCocoa;
  static const cream = StrawberryMilkColors.creamyWhite;
  static const rose = StrawberryMilkColors.strawberryPrimary;
  Color get berry => palette.primaryDeep;
  Color get fur => species.bodyColor;
  Color get accent => species.earInnerColor;
  final _pen = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _shape(Canvas c, Path path, Color color, [double stroke = 3]) {
    _art.fill(path, color, stroke);
  }

  void _oval(
    Canvas c,
    double x,
    double y,
    double rx,
    double ry,
    Color color, [
    double stroke = 0,
  ]) => _art.oval(x, y, rx, ry, color, stroke);

  // Design space is 160 by 160. The origin sits between the ears.
  @override
  void paint(Canvas c, Size size) {
    _art = CompanionArt(
      c,
      switch (species) {
        PetSpecies.mochiBunny => CompanionShape.bunny,
        PetSpecies.peachCat => CompanionShape.cat,
        PetSpecies.matchaBear => CompanionShape.bear,
        PetSpecies.lavenderPuppy => CompanionShape.puppy,
      },
      fur,
      accent,
      flat: flat,
    );
    c.save();
    c.scale(size.width / 160, size.height / 160);
    c.translate(80, 0);
    _oval(c, 0, 143, 56, 8, palette.primary.withValues(alpha: .22));
    if (stage == PetStage.egg) {
      _egg(c);
    } else {
      final grown = stage == PetStage.companion;
      if (!grown) {
        c.translate(0, 26);
        c.scale(.81);
      } else {
        _star(c, -61, 35, 8);
        _star(c, 64, 28, 5);
        _tail(c);
      }
      _shape(
        c,
        Path()
          ..moveTo(-32, 97)
          ..cubicTo(-46, 131, -33, 147, 0, 147)
          ..cubicTo(33, 147, 46, 131, 32, 97)
          ..close(),
        fur,
      );
      if (accessory == PetAccessory.cozyHoodie) {
        _hoodie(c);
      } else {
        _oval(c, 0, 124, 24, 18, cream);
      }
      for (final side in [-1, 1]) {
        c.save();
        c.scale(side.toDouble(), 1);
        _oval(c, 31, 136, 14, 10, fur, 3);
        _oval(c, 31, 138, 6, 3.5, accent);
        c.restore();
      }
      if (!grown) {
        c.translate(0, -4);
        c.scale(1.08);
      }
      if (accessory == PetAccessory.cozyHoodie) {
        // The hood sits behind the ears. The folded collar covers the seam.
        _oval(c, 0, 81, 61, 45, Color.lerp(palette.primary, cream, .3)!, 3);
      }
      _art.head(sleepy: sleepy);
      if (accessory == PetAccessory.cozyHoodie) _collar(c);
      if (accessory == PetAccessory.scarf) _scarf(c);
      for (final side in [-1.0, 1.0]) {
        _art.paw(side * (grown ? 30 : 19), 119, angle: side * .42);
      }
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
        ..moveTo(-45, 96)
        ..cubicTo(-45, 62, -24, 24, 0, 24)
        ..cubicTo(24, 24, 45, 62, 45, 96)
        ..quadraticBezierTo(0, 137, -45, 96),
      fur,
    );
    _oval(c, -16, 49, 6, 9, cream);
    _oval(c, 14, 54, 6, 5, accent);
    _oval(c, 24, 60, 3, 3, accent);
    c.save();
    c.translate(0, 23);
    c.scale(.73);
    _art.face(sleepy);
    if (accessory == PetAccessory.tinyGlasses) _glasses(c);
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
    } else if (accessory == PetAccessory.cozyHoodie) {
      c.save();
      c.translate(0, -10);
      c.scale(.96);
      _hoodie(c);
      _collar(c);
      c.restore();
    }
    for (final side in [-1.0, 1.0]) {
      _art.paw(side * 27, 100, angle: side * .18);
    }
    // Scale the headwear to the egg crown, leaving room for the sprout.
    c.translate(0, -5);
    c.scale(.8);
    _hat(c);
  }

  void _hoodie(Canvas c) {
    final hoodieFill = Color.lerp(palette.primary, cream, 0.35)!;
    final pocketFill = Color.lerp(palette.primaryDeep, cream, 0.55)!;
    // Soft pullover body
    _shape(
      c,
      Path()
        ..moveTo(-33, 102)
        ..cubicTo(-43, 126, -34, 145, 0, 145)
        ..cubicTo(34, 145, 43, 126, 33, 102)
        ..quadraticBezierTo(0, 112, -33, 102)
        ..close(),
      hoodieFill,
      2.6,
    );
    // Cozy front kangaroo pocket
    _shape(
      c,
      Path()
        ..moveTo(-16, 124)
        ..lineTo(16, 124)
        ..quadraticBezierTo(20, 138, 12, 140)
        ..lineTo(-12, 140)
        ..quadraticBezierTo(-20, 138, -16, 124)
        ..close(),
      pocketFill,
      2.0,
    );
  }

  void _collar(Canvas c) {
    _shape(
      c,
      Path()
        ..moveTo(-34, 107)
        ..quadraticBezierTo(0, 120, 34, 107)
        ..quadraticBezierTo(38, 121, 0, 121)
        ..quadraticBezierTo(-38, 121, -34, 107)
        ..close(),
      Color.lerp(palette.primary, cream, .55)!,
      2,
    );
    c.save();
    c.translate(0, 10);
    final cordPaint = Paint()
      ..color = cream
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    c.drawLine(const Offset(-7, 108), const Offset(-8, 120), cordPaint);
    c.drawLine(const Offset(7, 108), const Offset(8, 120), cordPaint);
    _oval(c, -8, 121, 2.5, 2.5, berry);
    _oval(c, 8, 121, 2.5, 2.5, berry);
    c.restore();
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
    _oval(c, 17, -1, 2.4, 1.6, cream);
    c.restore();
  }

  // Match CompanionArt.face in its own coordinate system, including eggs.
  void _glasses(Canvas c) {
    _pen.strokeWidth = 3;
    c.drawPath(
      Path()
        ..moveTo(-7, 75)
        ..quadraticBezierTo(0, 70, 7, 75),
      _pen,
    );
    for (final side in [-1.0, 1.0]) {
      c.save();
      c.scale(side, 1);
      c.drawLine(const Offset(35, 73), const Offset(48, 68), _pen);
      _oval(
        c,
        21,
        76,
        14.5,
        14.5,
        StrawberryMilkColors.sky.withValues(alpha: .13),
        3,
      );
      c.drawLine(
        const Offset(28, 68),
        const Offset(31, 72),
        Paint()
          ..color = cream
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.5,
      );
      c.restore();
    }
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
        _oval(c, 0, 0, 5.5, 5.5, berry, 2.5);
        _oval(c, -1.5, -2, 1.6, 1.2, cream);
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
      case PetAccessory.flowerCrown:
        for (final side in [-1.0, 1.0]) {
          c.save();
          c.scale(side, 1);
          _shape(
            c,
            Path()
              ..moveTo(29, 47)
              ..quadraticBezierTo(43, 33, 47, 40)
              ..quadraticBezierTo(44, 52, 29, 47),
            StrawberryMilkColors.matcha,
            2,
          );
          c.restore();
        }
        for (final i in [-2, 2, -1, 1, 0]) {
          c.save();
          c.translate(i * 16.0, 37 + i * i * 2.1);
          c.rotate(i * .21);
          final color = i.isEven ? cream : rose;
          final petal = Path()..moveTo(0, -8);
          for (var t = 0; t < 5; t++) {
            final a = t * math.pi * 2 / 5;
            petal.quadraticBezierTo(
              math.sin(a + math.pi / 5) * 16,
              -math.cos(a + math.pi / 5) * 16,
              math.sin(a + 2 * math.pi / 5) * 8,
              -math.cos(a + 2 * math.pi / 5) * 8,
            );
          }
          _shape(c, petal..close(), color, 1.9);
          _oval(c, 0, 0, 4.2, 4.2, StrawberryMilkColors.butter, 1.6);
          c.restore();
        }
      case PetAccessory.tinyGlasses:
        if (stage != PetStage.egg) _glasses(c);
      case PetAccessory.strawberryHat:
        c.translate(0, 40);
        _shape(
          c,
          Path()
            ..moveTo(-31, 3)
            ..cubicTo(-31, -31, 31, -31, 31, 3)
            ..close(),
          rose,
        );
        _shape(
          c,
          Path()
            ..moveTo(-32, 2)
            ..quadraticBezierTo(0, -6, 32, 2)
            ..quadraticBezierTo(37, 11, 28, 10)
            ..quadraticBezierTo(0, 5, -28, 10)
            ..quadraticBezierTo(-37, 11, -32, 2),
          StrawberryMilkColors.blushSurface,
          2.4,
        );
        _shape(
          c,
          Path()
            ..moveTo(-17, -19)
            ..quadraticBezierTo(-13, -28, -4, -24)
            ..quadraticBezierTo(-3, -36, 5, -30)
            ..lineTo(4, -24)
            ..quadraticBezierTo(14, -26, 17, -19)
            ..lineTo(6, -20)
            ..quadraticBezierTo(0, -9, -6, -20)
            ..close(),
          StrawberryMilkColors.matcha,
          2.2,
        );
        for (final dot in const [
          Offset(-19, -6),
          Offset(-11, -13),
          Offset(0, -7),
          Offset(11, -13),
          Offset(19, -6),
        ]) {
          _oval(c, dot.dx, dot.dy, 1.9, 2.5, cream);
        }
      case PetAccessory.cozyHoodie:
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
      old.palette != palette ||
      old.flat != flat;
}
