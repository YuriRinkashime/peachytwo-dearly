import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// Parsed block-level Markdown node for in-app release changelogs.
@immutable
sealed class ChangelogBlock {
  const ChangelogBlock();
}

final class ChangelogHeadingBlock extends ChangelogBlock {
  const ChangelogHeadingBlock({required this.level, required this.text});

  final int level; // 1, 2, or 3
  final String text;
}

final class ChangelogBulletBlock extends ChangelogBlock {
  const ChangelogBulletBlock({required this.text});

  final String text;
}

final class ChangelogNumberedBlock extends ChangelogBlock {
  const ChangelogNumberedBlock({required this.number, required this.text});

  final String number;
  final String text;
}

final class ChangelogRuleBlock extends ChangelogBlock {
  const ChangelogRuleBlock();
}

final class ChangelogParagraphBlock extends ChangelogBlock {
  const ChangelogParagraphBlock({required this.text});

  final String text;
}

/// Parsed inline Markdown token for bold, italic, inline code, and links.
@immutable
sealed class ChangelogInlineToken {
  const ChangelogInlineToken();
}

final class ChangelogPlainToken extends ChangelogInlineToken {
  const ChangelogPlainToken(this.text);
  final String text;
}

final class ChangelogBoldToken extends ChangelogInlineToken {
  const ChangelogBoldToken(this.text);
  final String text;
}

final class ChangelogItalicToken extends ChangelogInlineToken {
  const ChangelogItalicToken(this.text);
  final String text;
}

final class ChangelogCodeToken extends ChangelogInlineToken {
  const ChangelogCodeToken(this.text);
  final String text;
}

final class ChangelogLinkToken extends ChangelogInlineToken {
  const ChangelogLinkToken({required this.label, required this.url});
  final String label;
  final String url;
}

/// Pure-Dart GitHub Release Markdown parser for [ChangelogMarkdownView].
abstract final class ChangelogMarkdownParser {
  static final _installVerifyHeading = RegExp(
    r'^\s*#{1,6}\s*install\s*(?:&|and)\s*verify\b.*$',
    caseSensitive: false,
  );
  static final _sha256FooterLine = RegExp(
    r'^\s*(?:[-*>]+\s*)?(?:\*\*)?sha-?256(?:\*\*)?\s*[:=].*$',
    caseSensitive: false,
  );
  static final _headingLine = RegExp(r'^\s*(#{1,6})\s+(.+?)\s*#*\s*$');
  static final _ruleLine = RegExp(r'^\s*(?:---+|\*\*\*+|___+)\s*$');
  static final _bulletLine = RegExp(r'^\s*[-*]\s+(.+?)\s*$');
  static final _numberedLine = RegExp(r'^\s*(\d+)\.\s+(.+?)\s*$');

  /// Matches `code`, **bold**, [label](url), or *italic* in priority order.
  static final _inlinePattern = RegExp(
    r'`([^`]+)`|\*\*([^*\n]+)\*\*|\[([^\]]+)\]\(([^)\s]+)\)|(?<!\*)\*([^*\n]+)\*(?!\*)',
  );

  /// Removes trailing `## Install & Verify` sections and raw `SHA-256:` lines
  /// so in-app users only see clean, readable release notes while
  /// `UpdateService` still parses the raw release notes for checksums.
  static String stripInstallAndVerifyFooter(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = normalized.split('\n');
    final kept = <String>[];

    for (final line in lines) {
      if (_installVerifyHeading.hasMatch(line)) {
        break;
      }
      if (_sha256FooterLine.hasMatch(line)) {
        continue;
      }
      kept.add(line);
    }

    // Trim trailing blank lines and orphaned horizontal rules.
    while (kept.isNotEmpty &&
        (kept.last.trim().isEmpty || _ruleLine.hasMatch(kept.last))) {
      kept.removeLast();
    }

    return kept.join('\n').trim();
  }

  /// Parses GitHub Release Markdown into structured blocks.
  static List<ChangelogBlock> parseBlocks(
    String raw, {
    bool stripFooter = true,
  }) {
    final cleaned = stripFooter
        ? stripInstallAndVerifyFooter(raw)
        : raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    if (cleaned.isEmpty) return const [];

    final blocks = <ChangelogBlock>[];
    final paragraphBuffer = <String>[];

    void flushParagraph() {
      if (paragraphBuffer.isEmpty) return;
      blocks.add(ChangelogParagraphBlock(text: paragraphBuffer.join(' ')));
      paragraphBuffer.clear();
    }

    for (final rawLine in cleaned.split('\n')) {
      final line = rawLine.trimRight();
      final trimmed = line.trim();

      if (trimmed.isEmpty) {
        flushParagraph();
        continue;
      }

      if (_ruleLine.hasMatch(trimmed)) {
        flushParagraph();
        blocks.add(const ChangelogRuleBlock());
        continue;
      }

      final headingMatch = _headingLine.firstMatch(trimmed);
      if (headingMatch != null) {
        flushParagraph();
        final level = headingMatch[1]!.length.clamp(1, 3);
        blocks.add(
          ChangelogHeadingBlock(level: level, text: headingMatch[2]!.trim()),
        );
        continue;
      }

      final bulletMatch = _bulletLine.firstMatch(line);
      if (bulletMatch != null) {
        flushParagraph();
        blocks.add(ChangelogBulletBlock(text: bulletMatch[1]!.trim()));
        continue;
      }

      final numberedMatch = _numberedLine.firstMatch(line);
      if (numberedMatch != null) {
        flushParagraph();
        blocks.add(
          ChangelogNumberedBlock(
            number: numberedMatch[1]!,
            text: numberedMatch[2]!.trim(),
          ),
        );
        continue;
      }

      paragraphBuffer.add(trimmed);
    }

    flushParagraph();
    return blocks;
  }

  /// Parses inline spans (`**bold**`, `*italic*`, `` `code` ``, `[label](url)`).
  static List<ChangelogInlineToken> parseInline(String text) {
    if (text.isEmpty) return const [];
    final tokens = <ChangelogInlineToken>[];
    var cursor = 0;

    for (final match in _inlinePattern.allMatches(text)) {
      if (match.start > cursor) {
        tokens.add(ChangelogPlainToken(text.substring(cursor, match.start)));
      }
      if (match[1] != null) {
        tokens.add(ChangelogCodeToken(match[1]!));
      } else if (match[2] != null) {
        tokens.add(ChangelogBoldToken(match[2]!));
      } else if (match[3] != null && match[4] != null) {
        tokens.add(ChangelogLinkToken(label: match[3]!, url: match[4]!));
      } else if (match[5] != null) {
        tokens.add(ChangelogItalicToken(match[5]!));
      }
      cursor = match.end;
    }

    if (cursor < text.length) {
      tokens.add(ChangelogPlainToken(text.substring(cursor)));
    }
    return tokens;
  }
}

/// Renders GitHub Release Markdown cleanly using the active [DearlyTheme].
class ChangelogMarkdownView extends StatelessWidget {
  const ChangelogMarkdownView({
    super.key,
    required this.markdown,
    this.emptyFallback = 'A fresh version of Peachytwo Dearly is ready.',
    this.stripInstallVerifyFooter = true,
  });

  final String markdown;
  final String emptyFallback;
  final bool stripInstallVerifyFooter;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final textTheme = Theme.of(context).textTheme;
    final blocks = ChangelogMarkdownParser.parseBlocks(
      markdown,
      stripFooter: stripInstallVerifyFooter,
    );

    if (blocks.isEmpty) {
      return Text(emptyFallback, style: textTheme.bodyMedium);
    }

    final baseBodyStyle =
        textTheme.bodyMedium?.copyWith(
          color: palette.textPrimary,
          height: 1.52,
        ) ??
        TextStyle(color: palette.textPrimary, fontSize: 15, height: 1.5);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < blocks.length; i++)
          _buildBlock(
            context: context,
            block: blocks[i],
            previous: i > 0 ? blocks[i - 1] : null,
            palette: palette,
            textTheme: textTheme,
            baseBodyStyle: baseBodyStyle,
          ),
      ],
    );
  }

  Widget _buildBlock({
    required BuildContext context,
    required ChangelogBlock block,
    required ChangelogBlock? previous,
    required DearlyPalette palette,
    required TextTheme textTheme,
    required TextStyle baseBodyStyle,
  }) {
    final isFirst = previous == null;
    switch (block) {
      case ChangelogHeadingBlock(:final level, :final text):
        final style = switch (level) {
          1 => textTheme.titleLarge?.copyWith(color: palette.textPrimary),
          2 => textTheme.titleMedium?.copyWith(
            fontSize: 18,
            color: palette.emphasis,
            fontWeight: FontWeight.w700,
          ),
          _ => textTheme.titleSmall?.copyWith(
            color: palette.emphasis,
            fontWeight: FontWeight.w700,
          ),
        };
        return Padding(
          padding: EdgeInsets.only(top: isFirst ? 2 : 18, bottom: 4),
          child: Semantics(
            header: true,
            child: _buildInlineText(
              text: text,
              baseStyle: style ?? baseBodyStyle,
              palette: palette,
            ),
          ),
        );

      case ChangelogBulletBlock(:final text):
        return Padding(
          padding: EdgeInsets.only(
            top: previous is ChangelogBulletBlock ? 8 : (isFirst ? 0 : 6),
            bottom: 2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.only(right: 10, left: 2),
                  child: Text(
                    '•',
                    style: baseBodyStyle.copyWith(
                      color: palette.primaryDeep,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _buildInlineText(
                  text: text,
                  baseStyle: baseBodyStyle,
                  palette: palette,
                ),
              ),
            ],
          ),
        );

      case ChangelogNumberedBlock(:final number, :final text):
        return Padding(
          padding: EdgeInsets.only(
            top: previous is ChangelogNumberedBlock ? 4 : (isFirst ? 0 : 6),
            bottom: 2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '$number.',
                  style: baseBodyStyle.copyWith(
                    color: palette.emphasis,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: _buildInlineText(
                  text: text,
                  baseStyle: baseBodyStyle,
                  palette: palette,
                ),
              ),
            ],
          ),
        );

      case ChangelogRuleBlock():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, thickness: 1.1, color: palette.cardBorder),
        );

      case ChangelogParagraphBlock(:final text):
        return Padding(
          padding: EdgeInsets.only(top: isFirst ? 0 : 8, bottom: 2),
          child: _buildInlineText(
            text: text,
            baseStyle: baseBodyStyle,
            palette: palette,
          ),
        );
    }
  }

  Widget _buildInlineText({
    required String text,
    required TextStyle baseStyle,
    required DearlyPalette palette,
  }) {
    final tokens = ChangelogMarkdownParser.parseInline(text);
    if (tokens.length == 1 && tokens.first is ChangelogPlainToken) {
      return Text((tokens.first as ChangelogPlainToken).text, style: baseStyle);
    }

    final spans = <InlineSpan>[];
    for (final token in tokens) {
      switch (token) {
        case ChangelogPlainToken(:final text):
          spans.add(TextSpan(text: text));
        case ChangelogBoldToken(:final text):
          spans.add(
            TextSpan(
              text: text,
              style: baseStyle.copyWith(
                color: palette.emphasis,
                fontWeight: FontWeight.w900,
              ),
            ),
          );
        case ChangelogItalicToken(:final text):
          spans.add(
            TextSpan(
              text: text,
              style: baseStyle.copyWith(fontStyle: FontStyle.italic),
            ),
          );
        case ChangelogCodeToken(:final text):
          spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.surfaceSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.cardBorder, width: 0.9),
                ),
                child: Text(
                  text,
                  style: baseStyle.copyWith(
                    fontFamily: 'monospace',
                    fontSize: (baseStyle.fontSize ?? 14) - 1.5,
                    color: palette.emphasis,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          );
        case ChangelogLinkToken(:final label):
          spans.add(
            TextSpan(
              text: label,
              style: baseStyle.copyWith(
                color: palette.emphasis,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
                decorationColor: palette.primary,
              ),
            ),
          );
      }
    }

    return Text.rich(TextSpan(style: baseStyle, children: spans));
  }
}
