import AVFoundation
import Accelerate
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var musicChannel: MusicPlayerChannel?
  private var pinChannel: WindowPinChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    self.title = "Classic Code Editor"
    self.minSize = NSSize(width: 800, height: 600)

    RegisterGeneratedPlugins(registry: flutterViewController)
    let music = MusicPlayerChannel(messenger: flutterViewController.engine.binaryMessenger)
    musicChannel = music
    let pin = WindowPinChannel(
      messenger: flutterViewController.engine.binaryMessenger, window: self)
    pinChannel = pin
    super.awakeFromNib()
  }
}

/// The toolbar's pin button (`lib/services/window_pin_service.dart`): keeps the
/// window above other apps. Only the window reference is weak; the window owns
/// this channel's lifetime through `MainFlutterWindow`.
final class WindowPinChannel: NSObject {
  private let channel: FlutterMethodChannel
  private weak var window: NSWindow?

  init(messenger: FlutterBinaryMessenger, window: NSWindow) {
    channel = FlutterMethodChannel(name: "classic_code_editor/window", binaryMessenger: messenger)
    self.window = window
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setPinned":
      guard let pinned = call.arguments as? Bool else {
        result(FlutterError(code: "bad_arguments", message: "setPinned needs a bool", details: nil))
        return
      }
      guard let window = window else {
        result(FlutterError(code: "no_window", message: "the window is gone", details: nil))
        return
      }
      window.level = pinned ? .floating : .normal
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

/// MP3 playback for the player (`lib/services/music_service.dart`): the
/// system's `AVAudioEngine`, with a ten band equalizer between the song and the
/// output.
final class MusicPlayerChannel: NSObject {
  private static let frequencies: [Float] = [
    31, 62, 125, 250, 500, 1000, 2000, 3000, 4000, 6000, 8000, 12000, 16000,
  ]
  private static let fftLog2: vDSP_Length = 11
  private static let fftSize = 1 << 11

  private let channel: FlutterMethodChannel
  private let engine = AVAudioEngine()
  private let node = AVAudioPlayerNode()
  private let equalizer = AVAudioUnitEQ(numberOfBands: MusicPlayerChannel.frequencies.count)
  private var file: AVAudioFile?
  /// A second reader, so the visualizer never moves the one being played.
  private var analysisFile: AVAudioFile?
  private var playing = false
  /// Where the scheduled part of the song begins, and where to go on from.
  private var startSeconds = 0.0
  private var resumeSeconds = 0.0
  /// Numbers the scheduled parts: stopping one also calls its completion.
  private var generation = 0
  private lazy var fft = vDSP_create_fftsetup(Self.fftLog2, FFTRadix(kFFTRadix2))

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "classic_code_editor/music", binaryMessenger: messenger)
    super.init()
    for (band, frequency) in zip(equalizer.bands, Self.frequencies) {
      band.filterType = .parametric
      band.frequency = frequency
      // Narrower where the bands are half an octave apart.
      band.bandwidth = frequency < 2000 ? 1 : 0.6
      band.gain = 0
      band.bypass = false
    }
    engine.attach(node)
    engine.attach(equalizer)
    // Connected once. The player node converts every song to this format;
    // reconnecting a used engine for another one made it throw and quit.
    let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)
    engine.connect(node, to: equalizer, format: format)
    engine.connect(equalizer, to: engine.mainMixerNode, format: format)
    node.volume = 0.7
    // Plugging headphones in or out stops the engine.
    NotificationCenter.default.addObserver(
      self, selector: #selector(outputChanged),
      name: .AVAudioEngineConfigurationChange, object: engine)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "load":
      guard let path = call.arguments as? String else {
        result(FlutterError(code: "bad_arguments", message: "load needs a path", details: nil))
        return
      }
      load(path, result: result)
    case "play":
      play(result: result)
    case "pause":
      resumeSeconds = position()
      halt()
      result(nil)
    case "stop":
      resumeSeconds = 0
      halt()
      result(nil)
    case "seek":
      if let seconds = call.arguments as? Double {
        resumeSeconds = min(max(seconds, 0), duration)
        if playing {
          halt()
          play(result: result)
          return
        }
      }
      result(nil)
    case "setVolume":
      if let value = call.arguments as? Double {
        node.volume = Float(min(max(value, 0), 1))
      }
      result(nil)
    case "setEqualizer":
      if let gains = call.arguments as? [Double], gains.count == equalizer.bands.count {
        for (band, gain) in zip(equalizer.bands, gains) {
          band.gain = Float(gain)
        }
        // Turn everything down a little when boosting, so loud songs do not clip.
        equalizer.globalGain = -Float(max(0, gains.max() ?? 0)) / 2
      }
      result(nil)
    case "spectrum":
      result(spectrum(bands: 16))
    case "position":
      result(position())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private var duration: Double {
    guard let file = file else { return 0 }
    return Double(file.length) / file.processingFormat.sampleRate
  }

  private func load(_ path: String, result: FlutterResult) {
    halt()
    resumeSeconds = 0
    file = nil
    analysisFile = nil
    do {
      let next = try AVAudioFile(forReading: URL(fileURLWithPath: path))
      file = next
      // Only for the visualizer: without it the music still plays.
      analysisFile = try? AVAudioFile(forReading: URL(fileURLWithPath: path))
      result(duration)
    } catch {
      result(FlutterError(code: "load_failed", message: error.localizedDescription, details: nil))
    }
  }

  private func play(result: FlutterResult) {
    guard let file = file else {
      result(nil)
      return
    }
    halt()
    do {
      try engine.start()
    } catch {
      result(FlutterError(code: "play_failed", message: error.localizedDescription, details: nil))
      return
    }
    let rate = file.processingFormat.sampleRate
    let first = min(AVAudioFramePosition(resumeSeconds * rate), file.length)
    let count = file.length - first
    if count > 0 {
      startSeconds = Double(first) / rate
      let scheduled = generation
      node.scheduleSegment(
        file, startingFrame: first, frameCount: AVAudioFrameCount(count), at: nil,
        completionCallbackType: .dataPlayedBack
      ) { [weak self] _ in
        DispatchQueue.main.async { self?.finished(scheduled) }
      }
      node.play()
      playing = true
    } else if resumeSeconds > 0 {
      // A seek to the very end left nothing to play: the song is over. (Not for
      // an empty file at 0, which would then skip round the playlist for ever.)
      playing = true
      let scheduled = generation
      DispatchQueue.main.async { [weak self] in self?.finished(scheduled) }
    }
    result(nil)
  }

  private func halt() {
    generation += 1
    playing = false
    node.stop()
    engine.pause()
  }

  private func finished(_ scheduled: Int) {
    guard scheduled == generation else { return }
    resumeSeconds = 0
    halt()
    channel.invokeMethod("completed", arguments: nil)
  }

  private func position() -> Double {
    guard playing, let last = node.lastRenderTime, let time = node.playerTime(forNodeTime: last)
    else { return resumeSeconds }
    let seconds = startSeconds + Double(time.sampleTime) / time.sampleRate
    // Also remembered for when the output changes under the engine.
    resumeSeconds = min(max(seconds, 0), duration)
    return resumeSeconds
  }

  @objc private func outputChanged(_ notification: Notification) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.playing else { return }
      self.halt()
      self.play { error in
        if let error = error as? FlutterError {
          NSLog("Music could not go on: %@", error.message ?? error.code)
        }
      }
    }
  }

  /// The equalizer's gain (dB) nearest to `frequency`.
  private func gain(near frequency: Double) -> Double {
    let nearest = equalizer.bands.min {
      abs(log(Double($0.frequency) / frequency)) < abs(log(Double($1.frequency) / frequency))
    }
    return Double(nearest?.gain ?? 0)
  }

  /// The loudness of `bands` frequency bands (0...1, low to high) around the
  /// playing position, or an empty list when nothing is playing.
  private func spectrum(bands: Int) -> [Double] {
    let size = Self.fftSize
    guard playing, let file = analysisFile, let fft = fft,
      let buffer = AVAudioPCMBuffer(
        pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(size))
    else { return [] }
    let rate = file.processingFormat.sampleRate
    let frame = AVAudioFramePosition(position() * rate)
    file.framePosition = max(0, min(frame, file.length - AVAudioFramePosition(size)))
    do {
      try file.read(into: buffer, frameCount: AVAudioFrameCount(size))
    } catch {
      NSLog("Visualizer could not read the song: %@", error.localizedDescription)
      return []
    }
    guard let samples = buffer.floatChannelData?[0], Int(buffer.frameLength) == size else {
      return []
    }

    var window = [Float](repeating: 0, count: size)
    vDSP_hann_window(&window, vDSP_Length(size), Int32(vDSP_HANN_DENORM))
    var windowed = [Float](repeating: 0, count: size)
    vDSP_vmul(samples, 1, window, 1, &windowed, 1, vDSP_Length(size))

    var real = [Float](repeating: 0, count: size / 2)
    var imaginary = [Float](repeating: 0, count: size / 2)
    var power = [Float](repeating: 0, count: size / 2)
    real.withUnsafeMutableBufferPointer { realPointer in
      imaginary.withUnsafeMutableBufferPointer { imaginaryPointer in
        var split = DSPSplitComplex(
          realp: realPointer.baseAddress!, imagp: imaginaryPointer.baseAddress!)
        windowed.withUnsafeBufferPointer { input in
          input.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: size / 2) {
            vDSP_ctoz($0, 2, &split, 1, vDSP_Length(size / 2))
          }
        }
        vDSP_fft_zrip(fft, &split, 1, Self.fftLog2, FFTDirection(FFT_FORWARD))
        vDSP_zvmags(&split, 1, &power, 1, vDSP_Length(size / 2))
      }
    }

    // Bands spaced by ratio from 50 Hz to 14 kHz, as the ear hears pitch.
    let low = 50.0
    let ratio = 14000.0 / low
    let binWidth = rate / Double(size)
    let fullScale = Double(size) * Double(size) / 4
    return (0..<bands).map { band in
      let first = max(1, Int(low * pow(ratio, Double(band) / Double(bands)) / binWidth))
      let end = Int(low * pow(ratio, Double(band + 1) / Double(bands)) / binWidth)
      let last = min(size / 2 - 1, max(first, end))
      let strongest = Double(power[first...last].max() ?? 0)
      // The file is read before the equalizer, so its gain is added here.
      let centre = low * pow(ratio, (Double(band) + 0.5) / Double(bands))
      let decibels = 10 * log10(strongest / fullScale + 1e-12) + gain(near: centre)
      // High notes carry less energy; lift them a little so they still dance.
      return min(1, max(0, (decibels + Double(band) * 1.2 + 52) / 46))
    }
  }
}
