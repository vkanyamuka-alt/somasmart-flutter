import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:somasmart_flutter/core/utils/note_markdown.dart';
import 'package:somasmart_flutter/core/widgets/soma_markdown.dart';

// The same cases the website checks (src/lib/noteMarkdownCases.json).
final _cases = (jsonDecode(File('test/fixtures/note_markdown_cases.json').readAsStringSync()) as List)
    .cast<Map<String, dynamic>>();

/// Text shown outside equations, and the equations drawn.
({String text, List<Math> math}) _inspect(WidgetTester tester) {
  final math = tester.widgetList<Math>(find.byType(Math)).toList();
  final text = StringBuffer();
  for (final element in find.byType(RichText).evaluate()) {
    if (element.findAncestorWidgetOfExactType<Math>() != null) continue;
    text.write((element.widget as RichText).text.toPlainText());
    text.write('\n');
  }
  return (text: text.toString(), math: math);
}

void main() {
  group('note rendering cases (shared with the website)', () {
    for (final c in _cases) {
      testWidgets(c['name'] as String, (tester) async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SomaMarkdown(data: c['md'] as String, styleSheet: MarkdownStyleSheet()),
            ),
          ),
        ));
        expect(tester.takeException(), isNull);
        final (:text, :math) = _inspect(tester);
        expect(math.where((m) => m.parseError != null).map((m) => m.parseError.toString()), isEmpty);
        expect(math.length, c['math']);
        for (final t in (c['text'] as List? ?? const [])) {
          expect(text, contains(t));
        }
        for (final t in (c['notText'] as List? ?? const [])) {
          expect(text, isNot(contains(t)));
        }
      });
    }
  });

  group('normalizeNoteMarkdown', () {
    test('puts a one-line display equation on its own lines', () {
      expect(normalizeNoteMarkdown(r'$$x^2$$'), '\$\$\nx^2\n\$\$');
      expect(normalizeNoteMarkdown(r'  \[x^2\]'), '  \$\$\n  x^2\n  \$\$');
    });

    test('escapes money but keeps maths that starts with a number', () {
      expect(normalizeNoteMarkdown(r'costs $2 and $5'), r'costs \$2 and $5');
      expect(normalizeNoteMarkdown(r'solve $2x + 3 = 5$'), r'solve $2x + 3 = 5$');
      expect(normalizeNoteMarkdown(r'$ x = 1 $'), r'$ x = 1 $');
    });

    test('leaves code alone', () {
      expect(normalizeNoteMarkdown('```\n\\(a\\)\n```'), '```\n\\(a\\)\n```');
    });
  });

  testWidgets('a Markdown image is centred on the page, without a frame', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SomaMarkdown(
          data: 'Text\n\n![Ball on a slope](https://example.com/slope.png)\n\nMore',
          styleSheet: MarkdownStyleSheet(),
        ),
      ),
    ));
    await tester.pump();
    final image = find.byType(Image);
    expect((tester.widget<Image>(image).image as NetworkImage).url, 'https://example.com/slope.png');
    expect(find.ancestor(of: image, matching: find.byType(Center)), findsWidgets);
    expect(find.ancestor(of: image, matching: find.byType(DecoratedBox)), findsNothing);
  });

  group('illustrations (AI Diagram studio)', () {
    const url = 'https://files.example/illustrations/physics/0f8fad5b-d9cb-469f-a165-70867728950e/v2-3xqp7om4ad.svg';

    test('only approved illustration files count as illustrations', () {
      expect(isIllustrationUrl(Uri.parse(url)), isTrue);
      expect(isIllustrationUrl(Uri.parse('https://x.example/slope.png')), isFalse);
      expect(isIllustrationUrl(Uri.parse('https://x.example/other/diagram.svg')), isFalse);
    });

    testWidgets('a diagram is drawn as vectors, on a white card in dark mode, with its alt text', (tester) async {
      final sample = File('test/fixtures/illustration_sample.svg').readAsStringSync();
      final asked = <String>[];
      illustrationHttpClientForTests = MockClient((request) async {
        asked.add(request.url.toString());
        return http.Response(sample, 200, headers: {'content-type': 'image/svg+xml'});
      });
      addTearDown(() => illustrationHttpClientForTests = null);
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: SomaMarkdown(
            data: 'Before\n\n![Block floating in water]($url)\n\nAfter',
            styleSheet: MarkdownStyleSheet(),
          ),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(asked, [url]);
      expect(find.text('Block floating in water'), findsNothing); // drawn, not the fallback text
      final svg = find.byType(SvgPicture);
      expect(svg, findsOneWidget);
      expect(tester.widget<SvgPicture>(svg).semanticsLabel, 'Block floating in water');
      expect(find.byType(Image), findsNothing);
      final card = tester.widget<Container>(find.ancestor(of: svg, matching: find.byType(Container)).first);
      expect((card.decoration as BoxDecoration).color, Colors.white);
      expect(find.text('Before'), findsOneWidget);
      expect(find.text('After'), findsOneWidget);
    });

    test('the white surface: see-through diagrams in dark mode only', () {
      expect(NoteIllustration.needsSurface('transparent', Brightness.dark), isTrue);
      expect(NoteIllustration.needsSurface('transparent', Brightness.light), isFalse);
      expect(NoteIllustration.needsSurface('dark', Brightness.dark), isFalse);
      expect(NoteIllustration.needsSurface('#334455', Brightness.dark), isFalse);
    });

    test('flutter_svg reads the SVG the server writes (arrows as paths, title, desc)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final sample = File('test/fixtures/illustration_sample.svg').readAsStringSync();
      expect(sample, isNot(contains('<marker')));
      final bytes = await SvgStringLoader(sample).loadBytes(null);
      expect(bytes.lengthInBytes, greaterThan(0));
      // The check means something: a broken file is refused.
      await expectLater(() async => SvgStringLoader('<svg><g></svg>').loadBytes(null), throwsA(anything));
    });
  });

  group('convertMhchem', () {
    test('writes formulas, ions, states and arrows as plain TeX', () {
      expect(convertMhchem(r'\ce{2H2 + O2 -> 2H2O}'),
          r'2\mathrm{H_{2}} + \mathrm{O_{2}} \longrightarrow 2\mathrm{H_{2}O}');
      expect(convertMhchem(r'\ce{SO4^2-}'), r'\mathrm{SO_{4}}^{2-}');
      expect(convertMhchem(r'\ce{NaCl(aq)}'), r'\mathrm{NaCl}\,(\mathrm{aq})');
      expect(convertMhchem(r'\ce{CaCO3 ->[heat] CaO + CO2}'),
          r'\mathrm{CaCO_{3}} \xrightarrow{\text{heat}} \mathrm{CaO} + \mathrm{CO_{2}}');
    });
  });
}
