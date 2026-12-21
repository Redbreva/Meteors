import AVFoundation
import Foundation
import MeteorsCore

/// Dual-mode lock-free stereo audio engine:
/// - **BBC Micro mode (`hiResMode == false`):** authentic 1982 SN76489 square-wave & LFSR chip SFX (no music).
/// - **2027 Hi-Res mode (`hiResMode == true`):** ZERO square waves — lush procedural synthwave soundtrack
///   (filtered bass, warm detuned pad chords, gentle arpeggio, stereo ping-pong delay) + stereo-panned sci-fi Foley.
final class AudioEngine: @unchecked Sendable {
    struct QueuedEvent {
        let event: SoundEvent
        let pan: Float // -1 left .. +1 right
    }

    var enabled: Bool = true {
        didSet {
            lock.lock()
            enabledFlag = enabled
            if !enabled { pendingEvents.append(QueuedEvent(event: .stopSaucer, pan: 0)) }
            lock.unlock()
        }
    }

    var musicEnabled: Bool = true {
        didSet {
            lock.lock()
            musicFlag = musicEnabled
            lock.unlock()
        }
    }

    var hiResMode: Bool = true {
        didSet {
            lock.lock()
            hiResFlag = hiResMode
            lock.unlock()
        }
    }

    var musicPlayingState: Int = 0 { // 0 title, 1 playing, 2 paused
        didSet {
            lock.lock()
            stateFlag = musicPlayingState
            lock.unlock()
        }
    }

    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private let sampleRate: Double = 44_100
    private let lock = NSLock()
    private var pendingEvents: [QueuedEvent] = []
    private var enabledFlag = true
    private var musicFlag = true
    private var hiResFlag = true
    private var stateFlag = 0
    private var thrustFlag = false

    // Audio-thread-only BBC chip voices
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
    private var saucerHumActive = false
    private var saucerHumBaseFreq: Double = 320
    private var saucerHumPhase: Double = 0
    private var saucerHumLFO: Double = 0
    private var saucerIsSmall = false
    private var saucerPan: Float = 0

    // Audio-thread-only Hi-Res synth Foley voices (zero square waves: sine/triangle/LPF noise)
    private struct SciFiVoice {
        var freq: Double = 0
        var endFreq: Double = 0
        var amp: Double = 0
        var age: Double = 0
        var dur: Double = 0
        var phase: Double = 0
        var pan: Float = 0
        var isHarmonic: Bool = false
    }
    private var scifiVoices: [SciFiVoice] = []
    private var hiResBoomAmp: Double = 0
    private var hiResBoomFreq: Double = 90
    private var hiResBoomLP: Float = 0
    private var hiResBoomPan: Float = 0
    private var thrustLP: Float = 0

    // Audio-thread-only procedural 2027 synthwave music engine
    private var songTime: Double = 0
    private var bassPhase: Double = 0
    private var bassLP: Float = 0
    private var arpPhase: Double = 0
    private var padPhases: [Double] = [0, 0, 0, 0, 0, 0]
    private var delayBufL = [Float](repeating: 0, count: 16_384)
    private var delayBufR = [Float](repeating: 0, count: 16_384)
    private var delayIdx = 0
    private var currentState = 0
    private var activeHiRes = true

    init() {
        scifiVoices.reserveCapacity(16)
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self else { return noErr }
            self.render(frameCount: Int(frameCount), bufferList: audioBufferList)
            return noErr
        }
        self.sourceNode = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.34
        try? engine.start()
    }

    func play(_ event: SoundEvent, pan: Float = 0) {
        lock.lock()
        pendingEvents.append(QueuedEvent(event: event, pan: max(-0.75, min(0.75, pan))))
        lock.unlock()
    }

    func setThrust(_ active: Bool) {
        lock.lock()
        thrustFlag = active
        lock.unlock()
    }

    func setSaucerPan(_ pan: Float) {
        lock.lock()
        saucerPan = max(-0.75, min(0.75, pan))
        lock.unlock()
    }

    func silenceAll() {
        lock.lock()
        pendingEvents.removeAll()
        pendingEvents.append(QueuedEvent(event: .stopSaucer, pan: 0))
        thrustFlag = false
        lock.unlock()
    }

    private func bbcPitchToHz(_ pitch: Double) -> Double {
        let midi = 60.0 + (pitch - 53.0) / 4.0
        return 440.0 * pow(2.0, (midi - 69.0) / 12.0)
    }

    private func midiToHz(_ m: Double) -> Double {
        440.0 * pow(2.0, (m - 69.0) / 12.0)
    }

    private func triggerBBC(_ ev: SoundEvent) {
        switch ev {
        case .fire:
            toneVoices[0] = ToneVoice(freq: bbcPitchToHz(100), freqSlope: -3200, amp: 0.45, ampDecay: 2.8, timeLeft: 0.16, phase: 0)
        case .saucerFire:
            toneVoices[0] = ToneVoice(freq: bbcPitchToHz(170), freqSlope: -5200, amp: 0.36, ampDecay: 3.1, timeLeft: 0.15, phase: 0)
        case .extraShipBeep:
            toneVoices[1] = ToneVoice(freq: bbcPitchToHz(200), freqSlope: 0, amp: 0.38, ampDecay: 0.8, timeLeft: 0.08, phase: 0)
        case .meteorExplode:
            noiseAmp = 0.55; noiseDecay = 2.0; noiseTimeLeft = 0.28; noiseFreq = 1200
            toneVoices[2] = ToneVoice(freq: 110, freqSlope: -180, amp: 0.28, ampDecay: 2.2, timeLeft: 0.22, phase: 0)
        case .shipExplode:
            noiseAmp = 0.80; noiseDecay = 1.1; noiseTimeLeft = 0.72; noiseFreq = 780
            toneVoices[2] = ToneVoice(freq: 92, freqSlope: -65, amp: 0.38, ampDecay: 1.0, timeLeft: 0.55, phase: 0)
        case .largeSaucerHum:
            saucerHumActive = true; saucerHumBaseFreq = 260; saucerIsSmall = false
        case .smallSaucerHum:
            saucerHumActive = true; saucerHumBaseFreq = 490; saucerIsSmall = true
        case .stopSaucer:
            saucerHumActive = false
        case .heartbeatLow:
            toneVoices[3] = ToneVoice(freq: 65, freqSlope: -100, amp: 0.32, ampDecay: 8.0, timeLeft: 0.07, phase: 0)
        case .heartbeatHigh:
            toneVoices[3] = ToneVoice(freq: 78, freqSlope: -110, amp: 0.32, ampDecay: 8.0, timeLeft: 0.07, phase: 0)
        case .hyperspace:
            toneVoices[1] = ToneVoice(freq: 820, freqSlope: -1600, amp: 0.28, ampDecay: 1.6, timeLeft: 0.38, phase: 0)
        }
    }

    private func triggerHiRes(_ ev: SoundEvent, pan: Float) {
        if scifiVoices.count > 12 { scifiVoices.removeFirst() }
        switch ev {
        case .fire:
            // Punchy warm plasma bolt (sine+harmonic sweep)
            scifiVoices.append(SciFiVoice(freq: 980, endFreq: 165, amp: 0.34, age: 0, dur: 0.14, phase: 0, pan: pan, isHarmonic: true))
        case .saucerFire:
            scifiVoices.append(SciFiVoice(freq: 1480, endFreq: 320, amp: 0.24, age: 0, dur: 0.13, phase: 0, pan: pan, isHarmonic: true))
        case .extraShipBeep:
            scifiVoices.append(SciFiVoice(freq: midiToHz(72), endFreq: midiToHz(79), amp: 0.26, age: 0, dur: 0.16, phase: 0, pan: 0, isHarmonic: true))
        case .meteorExplode:
            hiResBoomAmp = max(hiResBoomAmp, 0.58)
            hiResBoomFreq = 92
            hiResBoomPan = pan
            scifiVoices.append(SciFiVoice(freq: 120, endFreq: 36, amp: 0.42, age: 0, dur: 0.36, phase: 0, pan: pan, isHarmonic: false))
        case .shipExplode:
            hiResBoomAmp = 0.92
            hiResBoomFreq = 68
            hiResBoomPan = pan
            scifiVoices.append(SciFiVoice(freq: 96, endFreq: 26, amp: 0.58, age: 0, dur: 0.78, phase: 0, pan: pan, isHarmonic: false))
        case .largeSaucerHum:
            saucerHumActive = true; saucerHumBaseFreq = 148; saucerIsSmall = false
        case .smallSaucerHum:
            saucerHumActive = true; saucerHumBaseFreq = 262; saucerIsSmall = true
        case .stopSaucer:
            saucerHumActive = false
        case .heartbeatLow:
            scifiVoices.append(SciFiVoice(freq: 58, endFreq: 38, amp: 0.28, age: 0, dur: 0.16, phase: 0, pan: 0, isHarmonic: false))
        case .heartbeatHigh:
            scifiVoices.append(SciFiVoice(freq: 69, endFreq: 46, amp: 0.26, age: 0, dur: 0.14, phase: 0, pan: 0, isHarmonic: false))
        case .hyperspace:
            scifiVoices.append(SciFiVoice(freq: 190, endFreq: 980, amp: 0.28, age: 0, dur: 0.38, phase: 0, pan: pan, isHarmonic: true))
            scifiVoices.append(SciFiVoice(freq: 520, endFreq: 110, amp: 0.22, age: 0, dur: 0.42, phase: 0, pan: -pan, isHarmonic: false))
        }
    }

    private func nextNoise() -> Float {
        let bit = ((lfsr >> 0) ^ (lfsr >> 2) ^ (lfsr >> 3) ^ (lfsr >> 5)) & 1
        lfsr = (lfsr >> 1) | (bit << 15)
        return (lfsr & 1) == 0 ? 1.0 : -1.0
    }

    private func render(frameCount: Int, bufferList: UnsafeMutablePointer<AudioBufferList>) {
        var events: [QueuedEvent] = []
        let sfxOn: Bool
        let musOn: Bool
        let isThrusting: Bool
        let curPan: Float

        // Single lock per buffer — ZERO locks in sample loop
        lock.lock()
        sfxOn = enabledFlag
        musOn = musicFlag
        activeHiRes = hiResFlag
        currentState = stateFlag
        isThrusting = thrustFlag
        curPan = saucerPan
        if !pendingEvents.isEmpty {
            events = pendingEvents
            pendingEvents.removeAll(keepingCapacity: true)
        }
        lock.unlock()

        for q in events {
            if q.event == .stopSaucer {
                saucerHumActive = false
            } else if sfxOn {
                if activeHiRes {
                    triggerHiRes(q.event, pan: q.pan)
                } else {
                    triggerBBC(q.event)
                }
            }
        }

        let abl = UnsafeMutableAudioBufferListPointer(bufferList)
        guard abl.count >= 2,
              let outL = abl[0].mData?.assumingMemoryBound(to: Float.self),
              let outR = abl[1].mData?.assumingMemoryBound(to: Float.self) else { return }

        let dt = 1.0 / sampleRate
        let twoPi = 2.0 * Double.pi

        // D-minor cosmic synthwave progression (D2 -> Bb1 -> C2 -> A1)
        let bassRoots: [Double] = [38, 34, 36, 33]
        let padChords: [[Double]] = [
            [50, 53, 57], // Dm
            [46, 50, 53], // Bb
            [48, 52, 55], // C
            [45, 48, 52], // Am
        ]
        let arpOffsets: [Double] = [0, 3, 7, 12, 7, 3, 10, 7]

        for i in 0..<frameCount {
            var L: Float = 0
            var R: Float = 0

            if activeHiRes {
                // ---------- 1. Procedural 2027 Synthwave Music (ZERO square waves) ----------
                if musOn && currentState != 2 {
                    songTime += dt
                    let playing = (currentState == 1)
                    let bpm: Double = playing ? (saucerHumActive ? 114.0 : 102.0) : 78.0
                    let beatLen = 60.0 / bpm
                    let barIdx = Int(songTime / (beatLen * 4.0)) % 4
                    let step = Int(songTime / (beatLen * 0.5)) % 8
                    let stepFrac = (songTime / (beatLen * 0.5)).truncatingRemainder(dividingBy: 1.0)

                    // Warm filtered triangle/sine bassline
                    let bassMidi = bassRoots[barIdx] + (saucerHumActive && step % 2 == 1 ? 1.0 : 0.0)
                    let bassFreq = midiToHz(bassMidi)
                    bassPhase += bassFreq * dt
                    if bassPhase >= 1.0 { bassPhase -= 1.0 }
                    let tri = Float(4.0 * abs(bassPhase - 0.5) - 1.0)
                    let rawBass = tri * 0.72 + Float(sin(bassPhase * twoPi)) * 0.28
                    let envB = playing ? Float(exp(-stepFrac * 3.8)) : Float(0.32)
                    bassLP += (rawBass - bassLP) * (playing ? 0.045 : 0.020)
                    let bSig = bassLP * envB * (playing ? 0.22 : 0.10)
                    L += bSig; R += bSig

                    // Lush stereo detuned cosmic pad (pure sine + gentle fifths)
                    let chord = padChords[barIdx]
                    var pL: Float = 0, pR: Float = 0
                    for (ci, note) in chord.enumerated() {
                        let f = midiToHz(note)
                        padPhases[ci] += (f * 0.997) * dt
                        padPhases[ci + 3] += (f * 1.003) * dt
                        if padPhases[ci] >= 1.0 { padPhases[ci] -= 1.0 }
                        if padPhases[ci + 3] >= 1.0 { padPhases[ci + 3] -= 1.0 }
                        pL += Float(sin(padPhases[ci] * twoPi)) * 0.055
                        pR += Float(sin(padPhases[ci + 3] * twoPi)) * 0.055
                    }
                    L += pL * (playing ? 0.75 : 1.05)
                    R += pR * (playing ? 0.75 : 1.05)

                    // Gentle shimmer arpeggio + ping-pong stereo delay
                    let arpNote = chord[0] + 12.0 + arpOffsets[step]
                    arpPhase += midiToHz(arpNote) * dt
                    if arpPhase >= 1.0 { arpPhase -= 1.0 }
                    let arpEnv = Float(exp(-stepFrac * (playing ? 5.2 : 3.2)))
                    let arpDry = Float(sin(arpPhase * twoPi)) * arpEnv * (playing ? 0.068 : 0.045)
                    let dL = delayBufL[delayIdx]
                    let dR = delayBufR[delayIdx]
                    delayBufL[delayIdx] = arpDry + dR * 0.36
                    delayBufR[delayIdx] = dL * 0.36
                    delayIdx = (delayIdx + 1) % delayBufL.count
                    L += arpDry * 0.75 + dL * 0.65
                    R += arpDry * 0.55 + dR * 0.65
                }

                // ---------- 2. Stereo Sci-Fi Foley SFX (zero square waves) ----------
                if sfxOn {
                    var kept: Int = 0
                    for vi in 0..<scifiVoices.count {
                        var v = scifiVoices[vi]
                        v.age += dt
                        if v.age >= v.dur { continue }
                        let t = v.age / v.dur
                        let f = v.freq + (v.endFreq - v.freq) * (1.0 - pow(1.0 - t, 1.8))
                        v.phase += f * dt
                        if v.phase >= 1.0 { v.phase -= 1.0 }
                        let env = Float(pow(1.0 - t, 1.6)) * Float(v.amp)
                        let s = Float(sin(v.phase * twoPi)) * (v.isHarmonic ? 0.78 : 1.0)
                            + (v.isHarmonic ? Float(sin(v.phase * twoPi * 2.0)) * 0.22 : 0)
                        let sig = s * env
                        L += sig * (1.0 - max(0, v.pan))
                        R += sig * (1.0 + min(0, v.pan))
                        scifiVoices[kept] = v
                        kept += 1
                    }
                    if kept < scifiVoices.count { scifiVoices.removeSubrange(kept..<scifiVoices.count) }

                    // Filtered sub-bass explosion crackle
                    if hiResBoomAmp > 0.004 {
                        hiResBoomAmp *= (1.0 - dt * 3.1)
                        let raw = nextNoise()
                        hiResBoomLP += (raw - hiResBoomLP) * Float(min(0.22, hiResBoomFreq / sampleRate * 14.0))
                        let b = hiResBoomLP * Float(hiResBoomAmp) * 0.55
                        L += b * (1.0 - max(0, hiResBoomPan))
                        R += b * (1.0 + min(0, hiResBoomPan))
                    }

                    // Warm resonant saucer Doppler beacon (pure sine + FM, no square waves)
                    if saucerHumActive {
                        saucerHumLFO += (saucerIsSmall ? 6.8 : 3.8) * dt
                        if saucerHumLFO >= 1.0 { saucerHumLFO -= 1.0 }
                        let lfo = sin(saucerHumLFO * twoPi)
                        let f = saucerHumBaseFreq + lfo * (saucerIsSmall ? 58.0 : 34.0)
                        saucerHumPhase += f * dt
                        if saucerHumPhase >= 1.0 { saucerHumPhase -= 1.0 }
                        let s = Float(sin(saucerHumPhase * twoPi) * 0.7 + sin(saucerHumPhase * twoPi * 1.5) * 0.3) * 0.13
                        L += s * (1.0 - max(0, curPan))
                        R += s * (1.0 + min(0, curPan))
                    }

                    // Smooth filtered ion thruster rumble
                    if isThrusting {
                        thrustLP += (nextNoise() - thrustLP) * 0.032
                        let th = thrustLP * 0.24
                        L += th; R += th
                    }
                }
            } else if sfxOn {
                // ---------- Authentic 1982 BBC Micro SN76489 Mono Chip Audio ----------
                var sample: Float = 0
                for v in 0..<toneVoices.count {
                    if toneVoices[v].timeLeft > 0 && toneVoices[v].amp > 0.002 {
                        toneVoices[v].timeLeft -= dt
                        toneVoices[v].freq = max(35, toneVoices[v].freq + toneVoices[v].freqSlope * dt)
                        toneVoices[v].amp = max(0, toneVoices[v].amp * (1.0 - toneVoices[v].ampDecay * dt))
                        toneVoices[v].phase += toneVoices[v].freq * dt
                        if toneVoices[v].phase >= 1.0 { toneVoices[v].phase -= 1.0 }
                        sample += (toneVoices[v].phase < 0.5 ? 1.0 : -1.0) * Float(toneVoices[v].amp)
                    }
                }
                if saucerHumActive {
                    saucerHumLFO += 6.5 * dt
                    if saucerHumLFO >= 1.0 { saucerHumLFO -= 1.0 }
                    let mod = sin(saucerHumLFO * twoPi) * (saucerHumBaseFreq * 0.22)
                    saucerHumPhase += (saucerHumBaseFreq + mod) * dt
                    if saucerHumPhase >= 1.0 { saucerHumPhase -= 1.0 }
                    sample += (saucerHumPhase < 0.5 ? 1.0 : -1.0) * 0.14
                }
                if noiseTimeLeft > 0 && noiseAmp > 0.002 {
                    noiseTimeLeft -= dt
                    noiseAmp = max(0, noiseAmp * (1.0 - noiseDecay * dt))
                    noiseClock += noiseFreq * dt
                    if noiseClock >= 1.0 {
                        noiseClock -= 1.0
                        noiseOut = nextNoise()
                    }
                    sample += noiseOut * Float(noiseAmp)
                } else if isThrusting {
                    noiseClock += 420.0 * dt
                    if noiseClock >= 1.0 {
                        noiseClock -= 1.0
                        noiseOut = nextNoise()
                    }
                    sample += noiseOut * 0.12
                }
                let mono = sample * 0.52
                L = mono; R = mono
            }

            outL[i] = max(-0.85, min(0.85, L * 0.85))
            outR[i] = max(-0.85, min(0.85, R * 0.85))
        }
    }
}
