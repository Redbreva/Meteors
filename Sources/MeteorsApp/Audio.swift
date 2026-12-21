import AVFoundation
import Foundation
import MeteorsCore

/// Lock-free real-time BBC Micro SN76489-style synthesizer faithfully modelling
/// Neil Raine's `MetSrc` sound table (`snd0..snd4`) and `ENVELOPE 1..4` definitions.
final class AudioEngine: @unchecked Sendable {
    var enabled: Bool = true {
        didSet {
            lock.lock()
            enabledFlag = enabled
            if !enabled { pendingEvents.append(.stopSaucer) }
            lock.unlock()
        }
    }

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private let sampleRate: Double = 44_100
    private let lock = NSLock()
    private var pendingEvents: [SoundEvent] = []
    private var enabledFlag = true

    // Audio-thread-only state (never locked per sample)
    private struct ToneVoice {
        var freq: Double = 0
        var freqSlope: Double = 0
        var amp: Double = 0
        var ampDecay: Double = 0
        var timeLeft: Double = 0
        var phase: Double = 0
    }
    private var toneVoices = [ToneVoice](repeating: ToneVoice(), count: 4)
    private var noiseAmp: Double = 0
    private var noiseDecay: Double = 0
    private var noiseTimeLeft: Double = 0
    private var noiseClock: Double = 0
    private var noiseFreq: Double = 1400
    private var lfsr: UInt16 = 0xACE1
    private var noiseOut: Float = 0

    // Continuous saucer hum
    private var saucerHumActive = false
    private var saucerHumBaseFreq: Double = 320
    private var saucerHumPhase: Double = 0
    private var saucerHumLFO: Double = 0

    // Subtle thrust hiss while accelerating
    private var thrustActive = false
    private var thrustFlag = false

    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            self.render(frameCount: Int(frameCount), bufferList: audioBufferList)
            return noErr
        }
        self.sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.28
        try? engine.start()
    }

    func play(_ event: SoundEvent) {
        lock.lock()
        pendingEvents.append(event)
        lock.unlock()
    }

    func setThrust(_ active: Bool) {
        lock.lock()
        thrustFlag = active
        lock.unlock()
    }

    func silenceAll() {
        lock.lock()
        pendingEvents.removeAll()
        pendingEvents.append(.stopSaucer)
        thrustFlag = false
        lock.unlock()
    }

    private func bbcPitchToHz(_ pitch: Double) -> Double {
        // BBC Micro SOUND pitch: 53 ≈ middle C (261.6 Hz), 4 steps per semitone
        let midi = 60.0 + (pitch - 53.0) / 4.0
        return 440.0 * pow(2.0, (midi - 69.0) / 12.0)
    }

    private func trigger(_ ev: SoundEvent) {
        switch ev {
        case .fire:
            // snd[0]: ch2, env1 (pitch sweep down from 100), dur 10 (0.5s shortened to snappy laser)
            toneVoices[0] = ToneVoice(freq: bbcPitchToHz(100), freqSlope: -3200, amp: 0.45, ampDecay: 2.8, timeLeft: 0.16, phase: 0)
        case .saucerFire:
            // snd[6]: ch2, env1, pitch 170
            toneVoices[0] = ToneVoice(freq: bbcPitchToHz(170), freqSlope: -5200, amp: 0.36, ampDecay: 3.1, timeLeft: 0.15, phase: 0)
        case .extraShipBeep:
            // snd[1]: ch3, amp -15, pitch 200, dur 2 (0.1s)
            toneVoices[1] = ToneVoice(freq: bbcPitchToHz(200), freqSlope: 0, amp: 0.38, ampDecay: 0.8, timeLeft: 0.08, phase: 0)
        case .meteorExplode:
            // snd[2]+snd[3]: noise + low rumble
            noiseAmp = 0.55; noiseDecay = 2.0; noiseTimeLeft = 0.28; noiseFreq = 1200
            toneVoices[2] = ToneVoice(freq: 110, freqSlope: -180, amp: 0.28, ampDecay: 2.2, timeLeft: 0.22, phase: 0)
        case .shipExplode:
            // snd[4]+snd[5]: heavy explosion noise + low tone
            noiseAmp = 0.80; noiseDecay = 1.1; noiseTimeLeft = 0.72; noiseFreq = 780
            toneVoices[2] = ToneVoice(freq: 92, freqSlope: -65, amp: 0.38, ampDecay: 1.0, timeLeft: 0.55, phase: 0)
        case .largeSaucerHum:
            saucerHumActive = true
            saucerHumBaseFreq = 260
        case .smallSaucerHum:
            saucerHumActive = true
            saucerHumBaseFreq = 490
        case .stopSaucer:
            saucerHumActive = false
        case .heartbeatLow:
            // snd[9]: ch3, pitch 0
            toneVoices[3] = ToneVoice(freq: 65, freqSlope: -100, amp: 0.32, ampDecay: 8.0, timeLeft: 0.07, phase: 0)
        case .heartbeatHigh:
            // snd[10]: ch3, pitch 4
            toneVoices[3] = ToneVoice(freq: 78, freqSlope: -110, amp: 0.32, ampDecay: 8.0, timeLeft: 0.07, phase: 0)
        case .hyperspace:
            toneVoices[1] = ToneVoice(freq: 820, freqSlope: -1600, amp: 0.28, ampDecay: 1.6, timeLeft: 0.38, phase: 0)
        }
    }

    private func render(frameCount: Int, bufferList: UnsafeMutablePointer<AudioBufferList>) {
        // Acquire lock ONCE per render callback
        var events: [SoundEvent] = []
        let isEnabled: Bool
        let isThrusting: Bool
        lock.lock()
        isEnabled = enabledFlag
        isThrusting = thrustFlag
        if !pendingEvents.isEmpty {
            events = pendingEvents
            pendingEvents.removeAll(keepingCapacity: true)
        }
        lock.unlock()

        for ev in events {
            if ev == .stopSaucer || isEnabled {
                trigger(ev)
            }
        }
        thrustActive = isEnabled && isThrusting

        let abl = UnsafeMutableAudioBufferListPointer(bufferList)
        guard let out = abl[0].mData?.assumingMemoryBound(to: Float.self) else { return }
        let dt = 1.0 / sampleRate

        for i in 0..<frameCount {
            if !isEnabled {
                out[i] = 0
                continue
            }
            var sample: Float = 0

            // Square-wave tone voices (SN76489-style)
            for v in 0..<toneVoices.count {
                if toneVoices[v].timeLeft > 0 && toneVoices[v].amp > 0.002 {
                    toneVoices[v].timeLeft -= dt
                    toneVoices[v].freq = max(35, toneVoices[v].freq + toneVoices[v].freqSlope * dt)
                    toneVoices[v].amp = max(0, toneVoices[v].amp * (1.0 - toneVoices[v].ampDecay * dt))
                    toneVoices[v].phase += toneVoices[v].freq * dt
                    if toneVoices[v].phase >= 1.0 { toneVoices[v].phase -= 1.0 }
                    let sq: Float = toneVoices[v].phase < 0.5 ? 1.0 : -1.0
                    sample += sq * Float(toneVoices[v].amp)
                }
            }

            // Continuous saucer warble (ENVELOPE 4 style)
            if saucerHumActive {
                saucerHumLFO += 6.5 * dt
                if saucerHumLFO >= 1.0 { saucerHumLFO -= 1.0 }
                let mod = sin(saucerHumLFO * 2.0 * Double.pi) * (saucerHumBaseFreq * 0.22)
                saucerHumPhase += (saucerHumBaseFreq + mod) * dt
                if saucerHumPhase >= 1.0 { saucerHumPhase -= 1.0 }
                sample += (saucerHumPhase < 0.5 ? 1.0 : -1.0) * 0.14
            }

            // LFSR white noise for explosions & subtle engine thrust
            if noiseTimeLeft > 0 && noiseAmp > 0.002 {
                noiseTimeLeft -= dt
                noiseAmp = max(0, noiseAmp * (1.0 - noiseDecay * dt))
                noiseClock += noiseFreq * dt
                if noiseClock >= 1.0 {
                    noiseClock -= 1.0
                    let bit = ((lfsr >> 0) ^ (lfsr >> 2) ^ (lfsr >> 3) ^ (lfsr >> 5)) & 1
                    lfsr = (lfsr >> 1) | (bit << 15)
                    noiseOut = (lfsr & 1) == 0 ? 1.0 : -1.0
                }
                sample += noiseOut * Float(noiseAmp)
            } else if thrustActive {
                noiseClock += 420.0 * dt
                if noiseClock >= 1.0 {
                    noiseClock -= 1.0
                    let bit = ((lfsr >> 0) ^ (lfsr >> 2) ^ (lfsr >> 3) ^ (lfsr >> 5)) & 1
                    lfsr = (lfsr >> 1) | (bit << 15)
                    noiseOut = (lfsr & 1) == 0 ? 1.0 : -1.0
                }
                sample += noiseOut * 0.12
            }

            out[i] = max(-0.85, min(0.85, sample * 0.55))
        }
    }
}
