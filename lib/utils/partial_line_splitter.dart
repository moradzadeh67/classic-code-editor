import 'dart:async';

/// Splits debugger output into lines like `LineSplitter`, but also releases an
/// unfinished line after [quietDelay] without new text.
///
/// A prompt such as `Enter x: ` has no newline, and the program then waits in
/// `scanf`: a plain line splitter would hold it until the input was typed.
///
/// Text for which [mustHold] is true is never released early, because it is
/// half of a line the debugger protocol has to read in one piece.
class PartialLineSplitter extends StreamTransformerBase<String, String> {
  const PartialLineSplitter({
    this.quietDelay = const Duration(milliseconds: 100),
  });

  /// How long an unfinished line waits for more text before it is released.
  final Duration quietDelay;

  /// Whether [partial] belongs to the debugger itself: a `@@BORLAND_...` or
  /// `@@ACK` line (possibly cut after its first `@`) or an `(lldb)` prompt.
  static bool mustHold(String partial) =>
      partial.contains('@@') ||
      partial.endsWith('@') ||
      partial.trimLeft().startsWith('(');

  @override
  Stream<String> bind(Stream<String> stream) {
    final controller = StreamController<String>();
    StreamSubscription<String>? subscription;
    Timer? timer;
    var partial = '';

    void release() {
      timer?.cancel();
      if (partial.isEmpty) return;
      final line = partial.endsWith('\r')
          ? partial.substring(0, partial.length - 1)
          : partial;
      partial = '';
      controller.add(line);
    }

    void onChunk(String chunk) {
      timer?.cancel();
      final parts = '$partial$chunk'.split('\n');
      partial = parts.removeLast();
      for (final part in parts) {
        controller.add(
          part.endsWith('\r') ? part.substring(0, part.length - 1) : part,
        );
      }
      if (partial.isNotEmpty && !mustHold(partial)) {
        timer = Timer(quietDelay, release);
      }
    }

    controller.onListen = () {
      subscription = stream.listen(
        onChunk,
        onError: controller.addError,
        onDone: () {
          release();
          controller.close();
        },
      );
    };
    controller.onCancel = () {
      timer?.cancel();
      return subscription?.cancel();
    };
    return controller.stream;
  }
}
