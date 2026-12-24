import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../domain/invite_code_validator.dart';

/// One editable value keeps Android paste, backspace and selection together.
class InviteCodeField extends StatefulWidget {
  const InviteCodeField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  @override
  State<InviteCodeField> createState() => _InviteCodeFieldState();
}

class _InviteCodeFieldState extends State<InviteCodeField> {
  static const length = InviteCodeValidator.codeLength;
  final _focus = FocusNode();
  int _tapped = 0;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _selectSlot() {
    final controller = widget.controller;
    final offset = _tapped.clamp(0, controller.text.length);
    controller.selection = TextSelection(
      baseOffset: offset,
      extentOffset: offset < controller.text.length ? offset + 1 : offset,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final reduced = context.reduceMotion;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        height: 58,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              onPointerDown: (event) {
                _tapped =
                    (event.localPosition.dx * length / context.size!.width)
                        .floor();
              },
              child: Semantics(
                label: 'Six-character invite code',
                child: TextField(
                  controller: widget.controller,
                  enabled: widget.enabled,
                  focusNode: _focus,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  decoration: null,
                  keyboardType: TextInputType.visiblePassword,
                  // Native drag handles would sit over the wrong visual slot.
                  selectionControls: emptyTextSelectionControls,
                  showCursor: false,
                  style: const TextStyle(color: Colors.transparent),
                  onTapAlwaysCalled: true,
                  onTap: _selectSlot,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'[\s-]+')),
                    TextInputFormatter.withFunction((old, next) {
                      final code = next.text.toUpperCase();
                      if (!RegExp(r'^[A-Z0-9]*$').hasMatch(code)) return old;
                      if (code.length > length) {
                        // Pasting a whole invite over a partially filled field.
                        final end = next.selection.end;
                        final inserted =
                            code.length -
                            old.text.length +
                            (old.selection.end - old.selection.start);
                        if (inserted != length || end < length) return old;
                        return TextEditingValue(
                          text: code.substring(end - length, end),
                          selection: const TextSelection.collapsed(
                            offset: length,
                          ),
                        );
                      }
                      return next.copyWith(
                        text: code,
                        composing: TextRange.empty,
                      );
                    }),
                  ],
                  onChanged: (value) {
                    HapticFeedback.selectionClick();
                    widget.onChanged();
                  },
                  onSubmitted: (_) => widget.onSubmitted(),
                ),
              ),
            ),
            IgnorePointer(
              child: ExcludeSemantics(
                child: ListenableBuilder(
                  listenable: Listenable.merge([widget.controller, _focus]),
                  builder: (context, _) {
                    final code = widget.controller.text;
                    final selection = widget.controller.selection;
                    return Row(
                      spacing: 5,
                      children: List.generate(length, (i) {
                        final filled = i < code.length;
                        final active =
                            _focus.hasFocus &&
                            (selection.isCollapsed
                                ? i == selection.start.clamp(0, length - 1)
                                : i >= selection.start && i < selection.end);
                        return Expanded(
                          child: AnimatedContainer(
                            duration: reduced ? Duration.zero : 160.ms,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: active || filled
                                  ? p.surfaceSoft
                                  : p.background,
                              border: Border.all(
                                color: active ? p.primaryDeep : p.cardBorder,
                                width: active ? 2 : 1.2,
                              ),
                              boxShadow:
                                  active &&
                                      context
                                          .dearlyGraphicsQuality
                                          .enableShadows
                                  ? [
                                      BoxShadow(
                                        color: p.selectionGlow,
                                        blurRadius: 8,
                                      ),
                                    ]
                                  : [],
                            ),
                            child: AnimatedSwitcher(
                              duration: reduced ? Duration.zero : 180.ms,
                              transitionBuilder: (child, animation) =>
                                  ScaleTransition(
                                    scale: animation,
                                    child: child,
                                  ),
                              child: filled
                                  ? FittedBox(
                                      key: ValueKey(code[i]),
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        code[i],
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall,
                                      ),
                                    )
                                  : Icon(
                                      Icons.remove_rounded,
                                      size: 15,
                                      color: active ? p.emphasis : p.cardBorder,
                                    ),
                            ),
                          ),
                        );
                      }),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
