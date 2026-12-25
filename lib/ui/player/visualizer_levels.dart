import 'dart:math' as math;

/// How the visualizer's columns move.
enum VisualizerMode {
  /// Columns follow the sound.
  bars,

  /// Columns plus a cap that jumps up at once and sinks slowly.
  peakHold,

  /// Columns that open from the middle row, up and down, with the sound.
  mirror;

  VisualizerMode get next => values[(index + 1) % values.length];
}

/// Smooths the raw spectrum into what the columns show. All values are 0..1.
class VisualizerLevels {
  VisualizerLevels(this.count)
    : levels = List<double>.filled(count, 0),
      peaks = List<double>.filled(count, 0),
      _holds = List<double>.filled(count, 0);

  static const double holdSeconds = 0.35;
  static const double peakFallPerSecond = 0.35;

  final int count;
  final List<double> levels;
  final List<double> peaks;
  final List<double> _holds;

  /// Whether nothing is lit any more, so repainting can stop.
  bool get isSilent => peaks.every((p) => p < 0.01);

  /// Moves [seconds] forward towards [target]; an empty target is silence.
  void step(List<double> target, double seconds) {
    for (var i = 0; i < count; i++) {
      final goal = target.isEmpty
          ? 0.0
          : target[i * target.length ~/ count].clamp(0.0, 1.0);
      final speed = goal > levels[i] ? 22.0 : 9.0;
      levels[i] += (goal - levels[i]) * math.min(1.0, seconds * speed);
      if (levels[i] >= peaks[i]) {
        peaks[i] = levels[i];
        _holds[i] = holdSeconds;
      } else if ((_holds[i] -= seconds) < 0) {
        peaks[i] = math.max(levels[i], peaks[i] - seconds * peakFallPerSecond);
      }
    }
  }

  /// Which of [rows] cells (0 = bottom) of [column] are lit in [mode].
  bool isLit(VisualizerMode mode, int column, int row, int rows) {
    final bar = (levels[column] * rows).round();
    switch (mode) {
      case VisualizerMode.bars:
        return row < bar;
      case VisualizerMode.peakHold:
        return row < bar ||
            (peaks[column] > 0.01 &&
                row == math.min(rows - 1, (peaks[column] * rows).round()));
      case VisualizerMode.mirror:
        return bar > 0 && (row * 2 - (rows - 1)).abs() <= bar;
    }
  }
}
