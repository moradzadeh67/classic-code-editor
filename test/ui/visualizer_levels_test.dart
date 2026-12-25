import 'package:classic_code_editor/ui/player/visualizer_levels.dart';
import 'package:flutter_test/flutter_test.dart';

/// The lit rows of the first column.
List<int> lit(VisualizerLevels levels, VisualizerMode mode) => [
  for (var row = 0; row < 8; row++)
    if (levels.isLit(mode, 0, row, 8)) row,
];

void main() {
  group('VisualizerLevels', () {
    test('rises fast and lights the column from the bottom', () {
      final levels = VisualizerLevels(4)..step([0.5], 1);
      expect('${lit(levels, VisualizerMode.bars)}', '[0, 1, 2, 3]');
    });

    test('the cap stays up after the column has fallen', () {
      final levels = VisualizerLevels(4)
        ..step([1], 1)
        ..step([], 0.2);
      expect(levels.peaks[0], 1);
      expect(levels.levels[0] < 0.2, true);
      expect(lit(levels, VisualizerMode.peakHold).last, 7);
    });

    test('the mirror opens from the middle, and silence lights none', () {
      final levels = VisualizerLevels(4)..step([0.5], 1);
      expect('${lit(levels, VisualizerMode.mirror)}', '[2, 3, 4, 5]');
      for (var i = 0; i < 20; i++) {
        levels.step([], 0.5);
      }
      expect(levels.isSilent, true);
      expect('${lit(levels, VisualizerMode.mirror)}', '[]');
    });
  });
}
