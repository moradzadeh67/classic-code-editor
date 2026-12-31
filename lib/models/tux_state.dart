/// The six moods of the Tux status monitor in the bottom panel header.
///
/// Pure data: the sprite, the two colors (as ARGB values, so this file stays
/// free of Flutter) and the pool of witty messages.
/// The colors are the same in every IDE theme, like the syntax palette. The
/// sprites are adapted from SuperTux; see `assets/tux_states/LICENSE_TUX.txt`.
enum TuxState {
  /// Default, while the user is typing.
  idle('idle', 0xFFC0C0C0, 0xFF000000, <String>[
    'Watching your keystrokes...',
    'Compiling in my head...',
    "Don't forget the semicolon ;",
    'Is it a feature or a bug?',
    'Keep calm and code on.',
    'Feeding the CPU some fresh code...',
    "No pressure, I'm just staring at you.",
    'Turning coffee into machine code...',
    'Your keyboard misses you already.',
    'Thinking is free. Try it sometime!',
    'Still waiting for your masterpiece...',
  ]),

  /// Build passed, no errors.
  success('success', 0xFF006400, 0xFFFFFFFF, <String>[
    '0 Errors! Are you a wizard?',
    'Clean build! Pure magic.',
    "AI's biggest achievement: convincing prompt-typers they’re Senior Devs.",
    'Linus would be proud.',
    'Ship it before you touch it!',
    'Zero warnings? Go buy a lottery ticket!',
    'Even the compiler is smiling right now.',
    'Flawless victory! Floppy disk worthy.',
    'Wow! You did something right!',
    'Even a broken clock gets it right twice a day!',
    "Don't get cocky. It was probably luck!",
    'Step aside! The new Steve Jobs has arrived!',
    "Elon Musk better pack his bags and start selling street food. You're taking over!",
  ]),

  /// Syntax or linter error.
  syntaxError('syntax_error', 0xFF8B0000, 0xFFFFFFFF, <String>[
    'Copy-paste failed successfully, huh?',
    'My eyes! Fix that typo!',
    'Did a cat walk on your keyboard?',
    "Brackets don't close themselves!",
    'Read the red squiggly line!',
    'Are you coding with your monitor turned off?',
    'Are you inventing a new programming language?',
    "Even Turbo Pascal wouldn't forgive that typo.",
    'The keyboard deserves an apology!',
    "That's not syntax. That's a cry for help!",
    'Even the compiler has lost faith in you!',
  ]),

  /// The build failed.
  compileError('compile_error', 0xFF000080, 0xFFFFFFFF, <String>[
    'Well... that escalated quickly.',
    'Press F to pay respects.',
    'Ctrl+Z is your best friend now.',
    'I had high hopes for this build...',
    'Time to check StackOverflow.',
    'So close, yet so far from compiling.',
    'My disappointment is immeasurable, fix the build.',
    'Linker is crying in the corner right now.',
    "I'm pretty sure the people who said you could code were just messing with you!",
    'Your code has trust issues with the compiler!',
    'The compiler is considering a career change!',
    "Your entry into the developer community was AI's darkest joke on humanity!",
  ]),

  /// Crash, fatal error or infinite loop.
  runtimeCrash('runtime_crash', 0xFF4B0082, 0xFFFFD700, <String>[
    'SEGFAULT! Run for your life!',
    'Core dumped! Look what you did!',
    'Maybe farming is a better career for you?',
    'Have you considered switching to Notepad?',
    'The CPU wants a restraining order against you.',
    'Pointer went rogue! Evacuate the RAM!',
    'Congrats, you just summoned a kernel panic!',
    'Divide by zero? Bold move, human.',
    'Your code just rage-quit!',
    'Even the bugs are confused by your code!',
    "AI's ultimate revenge on humanity? Giving idiots like you the power to write code!",
    "AI didn't just replace developers. It also let people like you become one!",
  ]),

  /// Compiler warnings, or (with [idleTimeoutMessages]) no typing for a while.
  warning('warning', 0xFFB8860B, 0xFF000000, <String>[
    "I'll pretend I didn't see that warning.",
    'Unused variable... lonely forever.',
    'Technical debt is growing...',
    'Warnings today, mystery bugs tomorrow morning.',
    "Coffee won't fix your code. Probably.",
    'Warnings are just bugs wearing formal clothes!',
  ]);

  const TuxState(this.id, this.backgroundArgb, this.textArgb, this.messages);

  /// Stable name, also the sprite's file stem (`syntax_error.gif`).
  final String id;

  /// Background color of the monitor, `0xAARRGGBB`.
  final int backgroundArgb;

  /// Text color of the monitor, `0xAARRGGBB`.
  final int textArgb;

  /// The messages one is picked from at random.
  final List<String> messages;

  /// Shown (in the [warning] state) when nothing was typed for a while.
  static const List<String> idleTimeoutMessages = <String>[
    'Typed two lines and exhausted? Take a break, hero!',
    'Hello? Anybody still coding?',
    'Going to sleep... Zzz...',
    'Still thinking, or did you fall asleep?',
    'Your progress bar is moving backwards!',
  ];

  /// Shown (in the [idle] state) for the first seconds after the user comes
  /// back from a long idle timeout.
  static const List<String> wakeUpMessages = <String>[
    'Oh look, you pressed a key! Need another nap?',
    "Whoa, slow down! Don't break the keyboard now.",
    'Welcome back from retirement! Ready for one more letter?',
    "Look who's pretending to be productive!",
    'One keystroke. What an achievement!',
    "Welcome back! Your code didn't miss you.",
  ];

  /// Asset path of the animated sprite.
  String get assetPath => 'assets/tux_states/$id.gif';

  /// The colored-pencil drawing of the same sprite.
  String get pencilAssetPath => 'assets/tux_states_pencil/$id.gif';

  /// Whether the monitor paints this state in the IDE theme's own panel and
  /// text colors (one look per theme) instead of [backgroundArgb] /
  /// [textArgb]. Only [idle] does, so it blends in until something happens.
  bool get followsTheme => this == idle;

  /// Whether switching into this state shakes the monitor.
  bool get shakes => this == syntaxError || this == runtimeCrash;

  /// The state named [id] (`'syntax_error'`), or `null` for an unknown name.
  static TuxState? fromId(String id) {
    for (final state in values) {
      if (state.id == id) return state;
    }
    return null;
  }
}
