import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:markdown/markdown.dart' as md;

import '../utils/note_markdown.dart';

/// Markdown with TeX maths, read the same way as on the website (see
/// note_markdown.dart). Notes and Ask Me answers use it with their own
/// [styleSheet]; maths takes its size and colour from the paragraph style.
class SomaMarkdown extends StatelessWidget {
  final String data;
  final MarkdownStyleSheet styleSheet;
  final bool selectable;

  /// Background behind display equations; none when null.
  final BoxDecoration? displayMathDecoration;

  /// Colour of TeX that cannot be drawn (shown as its source text).
  final Color errorColor;

  const SomaMarkdown({
    super.key,
    required this.data,
    required this.styleSheet,
    this.selectable = false,
    this.displayMathDecoration,
    this.errorColor = Colors.deepOrange,
  });

  @override
  Widget build(BuildContext context) {
    final base = styleSheet.p ?? const TextStyle(fontSize: 15);
    return MarkdownBody(
      data: normalizeNoteMarkdown(data),
      selectable: selectable,
      extensionSet: noteExtensionSet(),
      styleSheet: styleSheet,
      // ![alt](url) images sit centred on the page like a book figure.
      imageBuilder: (uri, title, alt) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: !uri.scheme.startsWith('http')
              ? Text(alt ?? '', style: base)
              : isIllustrationUrl(uri)
                  ? NoteIllustration(url: uri.toString(), alt: alt, base: base, errorColor: errorColor)
                  : Image.network(
                      uri.toString(),
                      semanticLabel: alt,
                      errorBuilder: (_, _, _) => Text(alt ?? '', style: base.copyWith(color: errorColor)),
                    ),
        ),
      ),
      builders: {
        'math': _MathBuilder(base: base, errorColor: errorColor),
        'mathBlock': _MathBuilder(
          base: base,
          errorColor: errorColor,
          display: true,
          decoration: displayMathDecoration,
        ),
      },
    );
  }
}

/// A diagram made in the admin panel's AI Diagram studio: an approved SVG
/// file at `.../illustrations/<subject>/<id>/v<N>-<random>.svg` (never changes
/// once written, so it can be cached for as long as the app likes).
/// For tests: where diagrams are fetched from (null: the network).
@visibleForTesting
set illustrationHttpClientForTests(http.Client? client) => NoteIllustration.debugHttpClient = client;

bool isIllustrationUrl(Uri uri) =>
    RegExp(r'/illustrations/[a-z0-9-]+/[0-9a-f-]{36}/v\d+-[a-z0-9]+\.svg$').hasMatch(uri.path);

/// The diagram drawn as vectors (Image.network cannot draw SVG). A
/// see-through diagram is drawn for a white page, so in dark mode it sits on
/// a white surface; in light mode the page is light and none is added. One
/// with its own background (light, dark or a colour) never gets one.
/// Used for `![alt](url)` references and for image blocks (note_diagrams.dart).
class NoteIllustration extends StatelessWidget {
  /// Tests give a fake client here (flutter test makes no real requests).
  @visibleForTesting
  static http.Client? debugHttpClient;

  final String url;
  final String? alt;
  final TextStyle base;
  final Color errorColor;

  /// transparent | light | dark | #rrggbb (from the image block; plain
  /// references are transparent).
  final String background;

  /// Fill the width given (blocks size it themselves); plain references cap at 720.
  final bool fill;

  const NoteIllustration({
    super.key,
    required this.url,
    required this.alt,
    required this.base,
    required this.errorColor,
    this.background = 'transparent',
    this.fill = false,
  });

  /// Whether this diagram gets the white surface (only see-through ones, only in dark mode).
  static bool needsSurface(String background, Brightness brightness) =>
      brightness == Brightness.dark && background.trim().toLowerCase() == 'transparent';

  @override
  Widget build(BuildContext context) {
    final surface = needsSurface(background, Theme.of(context).brightness);
    final picture = Container(
      width: double.infinity,
      padding: surface ? const EdgeInsets.all(8) : EdgeInsets.zero,
      decoration: surface ? BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)) : null,
      child: SvgPicture.network(
        url,
        httpClient: debugHttpClient,
        fit: BoxFit.contain,
        semanticsLabel: alt,
        placeholderBuilder: (_) => const SizedBox(
          height: 160,
          child: Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))),
        ),
        errorBuilder: (_, _, _) => Padding(
          padding: const EdgeInsets.all(12),
          child: Text(alt ?? '', textAlign: TextAlign.center, style: base.copyWith(color: errorColor)),
        ),
      ),
    );
    return fill ? picture : ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: picture);
  }
}

class _MathBuilder extends MarkdownElementBuilder {
  final TextStyle base;
  final Color errorColor;
  final bool display;
  final BoxDecoration? decoration;

  _MathBuilder({
    required this.base,
    required this.errorColor,
    this.display = false,
    this.decoration,
  });

  // Display equations are blocks of their own, not part of a paragraph.
  @override
  bool isBlockElement() => display;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final source = element.textContent.trim();
    final around = display ? base : (parentStyle ?? base);
    final size = around.fontSize ?? 15;
    final math = Math.tex(
      convertMhchem(source),
      mathStyle: display ? MathStyle.display : MathStyle.text,
      textStyle: TextStyle(fontSize: display ? size + 0.5 : size, color: around.color),
      onErrorFallback: (_) => Text(
        source,
        style: TextStyle(fontFamily: 'monospace', fontSize: size - 2, color: errorColor),
      ),
    );
    if (display) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: decoration == null
            ? const EdgeInsets.symmetric(vertical: 4)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: decoration,
        alignment: Alignment.center,
        child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: math),
      );
    }
    // A span on the text baseline, so inline maths lines up with the words.
    return Text.rich(TextSpan(children: [
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: math,
      ),
    ]));
  }
}
