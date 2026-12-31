import AVFoundation

/// Mikrofon ve hoparlör hattı (FAZ 5): AVAudioEngine tabanlıdır.
/// Mikrofon: 48 kHz mono 16-bit PCM üretir. Hoparlör: PC'den gelen 48 kHz mono 16-bit PCM'yi çalar.
final class AudioPipeline {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let lock = NSLock()
    private let sampleRate: Double = 48000
    private var playerAttached = false
    private var inputRunning = false
    private var outputRunning = false
    private var tapInstalled = false
    private var resampler = LinearResampler(sourceRate: 48000, targetRate: 48000)
    private var outputFormat: AVAudioFormat?

    /// Mikrofon PCM parçası (s16le, 48 kHz mono). Ağ iş parçacığından çağrılır.
    var onMicPcm: ((Data) -> Void)?
    /// Hata mesajı; ana iş parçacığında çağrılır.
    var onError: ((String) -> Void)?

    static func requestMicPermission(_ completion: @escaping (Bool) -> Void) {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        }
    }

    /// Mikrofonu başlatır; izin yoksa veya motor açılmazsa completion(false) ve onError çağrılır.
    func startInput(completion: @escaping (Bool) -> Void) {
        Self.requestMicPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.onError?("Mikrofon izni verilmedi. Ayarlar → WinosDock → Mikrofon iznini aç.")
                completion(false)
                return
            }
            self.lock.lock()
            self.inputRunning = true
            self.lock.unlock()
            self.restartEngine(completion: completion)
        }
    }

    func stopInput() {
        lock.lock()
        inputRunning = false
        lock.unlock()
        restartEngine()
    }

    /// Hoparlör çalmayı başlatır.
    func startOutput(completion: @escaping (Bool) -> Void) {
        lock.lock()
        outputRunning = true
        lock.unlock()
        restartEngine(completion: completion)
    }

    func stopOutput() {
        lock.lock()
        outputRunning = false
        lock.unlock()
        if player.isPlaying {
            player.stop()
        }
        restartEngine()
    }

    /// PC'den gelen 48 kHz mono 16-bit PCM'yi çalar.
    func enqueuePcm(_ data: Data) {
        let sampleCount = data.count / 2
        guard sampleCount > 0 else { return }
        let format = outputFormat ?? AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
        guard let format, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(sampleCount)) else {
            return
        }
        buffer.frameLength = AVAudioFrameCount(sampleCount)
        guard let target = buffer.floatChannelData?[0] else { return }
        data.withUnsafeBytes { raw in
            for i in 0..<sampleCount {
                let sample = raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)
                target[i] = Float(Int16(littleEndian: sample)) / 32768.0
            }
        }
        lock.lock()
        let ready = outputRunning && playerAttached
        lock.unlock()
        guard ready, engine.isRunning else { return }
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }

    private func restartEngine(completion: ((Bool) -> Void)? = nil) {
        lock.lock()
        let hasInput = inputRunning
        let hasOutput = outputRunning
        lock.unlock()
        if engine.isRunning {
            engine.stop()
        }
        removeTapIfNeeded()
        guard hasInput || hasOutput else {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            completion?(true)
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            if hasInput {
                try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            } else {
                try session.setCategory(.playback, mode: .default, options: [])
            }
            try session.setPreferredSampleRate(sampleRate)
            // Gecikmeyi en aza indir: küçük G/Ç tamponu (yaklaşık 5 ms).
            try? session.setPreferredIOBufferDuration(0.005)
            try session.setActive(true)
            if hasOutput {
                if !playerAttached {
                    engine.attach(player)
                    let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
                    engine.connect(player, to: engine.mainMixerNode, format: format)
                    outputFormat = format
                    playerAttached = true
                } else if let format = outputFormat {
                    engine.connect(player, to: engine.mainMixerNode, format: format)
                }
            }
            if hasInput {
                let input = engine.inputNode
                let format = input.outputFormat(forBus: 0)
                resampler = LinearResampler(sourceRate: format.sampleRate, targetRate: sampleRate)
                input.removeTap(onBus: 0)
                input.installTap(onBus: 0, bufferSize: 512, format: format) { [weak self] buffer, _ in
                    self?.handleInput(buffer)
                }
                tapInstalled = true
            }
            engine.prepare()
            try engine.start()
            if hasOutput && !player.isPlaying {
                player.play()
            }
            completion?(true)
        } catch {
            onError?("Ses motoru başlatılamadı: \(error.localizedDescription)")
            completion?(false)
        }
    }

    private func removeTapIfNeeded() {
        guard tapInstalled else { return }
        engine.inputNode.removeTap(onBus: 0)
        tapInstalled = false
    }

    /// Mikrofon tamponunu mono float'a indirir, 48 kHz'e çevirir ve 16-bit PCM paketi yollar.
    private func handleInput(_ buffer: AVAudioPCMBuffer) {
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return }
        let frames = Int(buffer.frameLength)
        let channelCount = Int(buffer.format.channelCount)
        let mono = UnsafeMutablePointer<Float>.allocate(capacity: frames)
        defer { mono.deallocate() }
        if channelCount > 1 {
            let first = channels[0]
            let second = channels[1]
            for i in 0..<frames {
                mono[i] = (first[i] + second[i]) * 0.5
            }
        } else {
            mono.update(from: channels[0], count: frames)
        }
        let pcm = resampler.process(mono, frames: frames)
        if !pcm.isEmpty {
            onMicPcm?(pcm)
        }
    }
}

/// Basit doğrusal örnekleme çevirici: kaynak hızından 48 kHz'e, bloklar arası süreklilik korunarak.
private struct LinearResampler {
    private let sourceRate: Double
    private let targetRate: Double
    private let step: Double
    private var pos: Double = 0
    private var last: Float = 0

    init(sourceRate: Double, targetRate: Double) {
        self.sourceRate = sourceRate
        self.targetRate = targetRate
        step = sourceRate > 0 && targetRate > 0 ? sourceRate / targetRate : 1
    }

    mutating func process(_ samples: UnsafePointer<Float>, frames: Int) -> Data {
        guard frames > 0 else { return Data() }
        if abs(sourceRate - targetRate) < 0.5 || step == 1 {
            return Self.pcm16(samples, count: frames)
        }
        var out = [Int16]()
        out.reserveCapacity(Int(Double(frames) / step) + 2)
        var p = pos
        while p < Double(frames) {
            let i0 = Int(floor(p))
            let frac = Float(p - Double(i0))
            let s0: Float = i0 < 0 ? last : samples[i0]
            let s1: Float = (i0 + 1) < frames ? samples[i0 + 1] : samples[frames - 1]
            let value = s0 + (s1 - s0) * frac
            let clamped = max(-1, min(1, value))
            out.append(Int16(clamped * 32767))
            p += step
        }
        last = samples[frames - 1]
        pos = p - Double(frames)
        var data = Data(capacity: out.count * 2)
        for value in out {
            var le = value.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        return data
    }

    private static func pcm16(_ samples: UnsafePointer<Float>, count: Int) -> Data {
        var data = Data(capacity: count * 2)
        for i in 0..<count {
            let clamped = max(-1, min(1, samples[i]))
            var le = Int16(clamped * 32767).littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        return data
    }
}
