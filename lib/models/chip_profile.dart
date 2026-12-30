/// The instruction set family of a supported microcontroller.
enum ChipArch { avr, arm, xtensa }

/// A plain data description of a supported microcontroller profile:
/// its toolchain prefix, compiler machine flags and physical memory sizes.
class ChipProfile {
  /// Stable identifier, e.g. `'atmega328p'` or `'stm32f103rb'`.
  final String id;

  /// Human readable name, e.g. `'ATmega328P'` or `'STM32F103RB'`.
  final String name;

  /// The instruction set family.
  final ChipArch arch;

  /// Prefix of the toolchain binaries, e.g. `'avr-'` or `'arm-none-eabi-'`.
  final String toolPrefix;

  /// Compiler flags that select the chip, e.g. `['-mmcu=atmega328p']`.
  final List<String> machineFlags;

  /// Flash memory size in bytes.
  final int flashBytes;

  /// RAM size in bytes.
  final int ramBytes;

  /// Creates an immutable chip profile.
  const ChipProfile({
    required this.id,
    required this.name,
    required this.arch,
    required this.toolPrefix,
    required this.machineFlags,
    required this.flashBytes,
    required this.ramBytes,
  });

  /// ATmega328P: 32 KB flash, 2 KB RAM.
  static const ChipProfile atmega328p = ChipProfile(
    id: 'atmega328p',
    name: 'ATmega328P (Uno / Nano)',
    arch: ChipArch.avr,
    toolPrefix: 'avr-',
    machineFlags: ['-mmcu=atmega328p'],
    flashBytes: 32768,
    ramBytes: 2048,
  );

  /// ATmega2560 (the Arduino Mega 2560 board): 256 KB flash, 8 KB RAM.
  static const ChipProfile atmega2560 = ChipProfile(
    id: 'atmega2560',
    name: 'ATmega2560 (Mega)',
    arch: ChipArch.avr,
    toolPrefix: 'avr-',
    machineFlags: ['-mmcu=atmega2560'],
    flashBytes: 262144,
    ramBytes: 8192,
  );

  /// ATmega32: 32 KB flash, 2 KB RAM.
  static const ChipProfile atmega32 = ChipProfile(
    id: 'atmega32',
    name: 'ATmega32',
    arch: ChipArch.avr,
    toolPrefix: 'avr-',
    machineFlags: ['-mmcu=atmega32'],
    flashBytes: 32768,
    ramBytes: 2048,
  );

  /// STM32F103RB: 128 KB flash, 20 KB RAM.
  static const ChipProfile stm32f103rb = ChipProfile(
    id: 'stm32f103rb',
    name: 'STM32F103RB',
    arch: ChipArch.arm,
    toolPrefix: 'arm-none-eabi-',
    machineFlags: ['-mcpu=cortex-m3', '-mthumb'],
    flashBytes: 131072,
    ramBytes: 20480,
  );

  /// STM32F103C8T6 (the "Blue Pill" board): 64 KB flash, 20 KB RAM.
  static const ChipProfile stm32f103c8 = ChipProfile(
    id: 'stm32f103c8',
    name: 'STM32F103C8 (Blue Pill)',
    arch: ChipArch.arm,
    toolPrefix: 'arm-none-eabi-',
    machineFlags: ['-mcpu=cortex-m3', '-mthumb'],
    flashBytes: 65536,
    ramBytes: 20480,
  );

  /// ESP32 (ESP32-WROOM-32 modules). The limits are not the chip's raw sizes:
  /// flash is the default application partition of the Arduino core (1.25 MB of
  /// the module's 4 MB), RAM is the static DRAM it allows (320 KB of 520 KB).
  static const ChipProfile esp32 = ChipProfile(
    id: 'esp32',
    name: 'ESP32 (WROOM-32)',
    arch: ChipArch.xtensa,
    toolPrefix: 'xtensa-esp32-elf-',
    machineFlags: ['-mlongcalls'],
    flashBytes: 1310720,
    ramBytes: 327680,
  );

  /// All known profiles.
  static const List<ChipProfile> all = [
    atmega328p,
    atmega2560,
    atmega32,
    stm32f103c8,
    stm32f103rb,
    esp32,
  ];

  /// The profile with [id], or atmega328p when unknown or null.
  static ChipProfile byId(String? id) {
    for (final profile in all) {
      if (profile.id == id) return profile;
    }
    return atmega328p;
  }
}

/// Section sizes reported by the Berkeley `size` tool.
class SectionSizes {
  /// Bytes of code (`.text`).
  final int text;

  /// Bytes of initialized data (`.data`).
  final int data;

  /// Bytes of zero-initialized data (`.bss`).
  final int bss;

  /// Creates immutable section sizes.
  const SectionSizes({
    required this.text,
    required this.data,
    required this.bss,
  });

  /// Flash usage: text + data.
  int get flash => text + data;

  /// Static RAM usage: data + bss.
  int get staticRam => data + bss;
}

/// One symbol reported by `nm -S --size-sort -l`.
class ChipSymbol {
  /// Symbol name (may contain spaces for demangled C++ names).
  final String name;

  /// Size in bytes.
  final int size;

  /// The single-letter `nm` type, e.g. `'T'`, `'D'` or `'B'`.
  final String type;

  /// Source file when `nm` reported one, otherwise null.
  final String? file;

  /// Source line when `nm` reported one, otherwise null.
  final int? line;

  /// Creates an immutable symbol entry.
  const ChipSymbol({
    required this.name,
    required this.size,
    required this.type,
    this.file,
    this.line,
  });
}

/// One stack frame entry from a compiler generated `.su` file.
class StackUsage {
  /// Source file name.
  final String file;

  /// 1-based source line.
  final int line;

  /// Function name, possibly a qualified C++ name.
  final String function;

  /// Frame size in bytes.
  final int bytes;

  /// Stack usage kind, e.g. `'static'`, `'dynamic'` or `'dynamic,bounded'`.
  final String kind;

  /// Creates an immutable stack usage entry.
  const StackUsage({
    required this.file,
    required this.line,
    required this.function,
    required this.bytes,
    required this.kind,
  });
}
