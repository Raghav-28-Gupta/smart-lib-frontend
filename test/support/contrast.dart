// test/support/contrast.dart
import 'dart:ui' show Color;

/// The WCAG contrast ratio of [a] and [b], from 1 (identical) to 21 (black on white).
/// The lighter colour's relative luminance over the darker one's, each plus 0.05.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}
