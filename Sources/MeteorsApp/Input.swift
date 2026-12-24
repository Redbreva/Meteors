import AppKit
import BBCController
import Foundation
import MeteorsCore
import simd

final class InputManager {
    private var heldKeyCodes = Set<UInt16>()
    private var shiftHeld = false
    private var capsHeld = false
    private var ctrlHeld = false

    let controllerMonitor = BBCControllerMonitor(startDiscovery: true)
    let controllerSession: BBCControllerSession

    var onFKey: ((Int) -> Void)?
    var onStartOrConfirm: (() -> Void)?
    var onEscape: (() -> Void)?
    var onTextCharacter: ((Character) -> Void)?
    var onBackspace: (() -> Void)?
    var textEntryActive = false

    init() {
        controllerSession = BBCControllerSession(
            monitor: controllerMonitor,
            allowedModes: [.keys, .joystick],
            defaults: .standard,
            defaultsKey: "controlMode"
        )
    }

    func clearAll() {
        heldKeyCodes.removeAll()
        shiftHeld = false
        capsHeld = false
        ctrlHeld = false
    }

    /// Space, Return or A has just started the game, and must be let go before it fires.
    func dropStartKeys() {
        heldKeyCodes.subtract([36, 49, 76])
        startHeld = true
    }

    private var startHeld = false
    private func padA(_ isPressed: Bool) -> Bool {
        if !isPressed { startHeld = false }
        return isPressed && !startHeld
    }

    func keyDown(_ code: UInt16, characters: String?, isRepeat: Bool = false) {
        if isRepeat, !textEntryActive { return }   // a key still held is not a new press
        if textEntryActive {
            if code == 51 { // backspace
                onBackspace?()
                return
            }
            if code == 36 || code == 76 { // return / enter
                onStartOrConfirm?()
                return
            }
            if code == 53 { // escape
                onEscape?()
                return
            }
            if let s = characters {
                for ch in s where ch.isASCII && ch >= " " && ch <= "~" {
                    onTextCharacter?(ch)
                }
            }
            return
        }

        // Function keys F1-F12 (matches BBCFrame KeyStrip.fKeyCodes)
        let fMap: [UInt16: Int] = [
            122: 1, 120: 2, 99: 3, 118: 4, 96: 5, 97: 6,
            98: 7, 100: 8, 101: 9, 109: 10, 103: 11, 111: 12,
        ]
        if let f = fMap[code] {
            onFKey?(f)
            return
        }

        if code == 53 { // Esc
            onEscape?()
            return
        }
        if code == 35 { // P
            onFKey?(2)
            return
        }
        if code == 5 { // G — toggle Hi-Res / BBC Micro
            onFKey?(12)
            return
        }
        heldKeyCodes.insert(code)
        if code == 36 || code == 76 || code == 49 { // Return / Enter / Space
            onStartOrConfirm?()
        }
    }

    func keyUp(_ code: UInt16) {
        heldKeyCodes.remove(code)
    }

    func flagsChanged(_ flags: NSEvent.ModifierFlags) {
        shiftHeld = flags.contains(.shift)
        capsHeld = flags.contains(.capsLock)
        ctrlHeld = flags.contains(.control)
    }

    func currentInput() -> InputState {
        // Keyboard always works (safety fallback even in JOYSTICK mode)
        // Arrow Left(123), A(0), Z(6) | Arrow Right(124), D(2), X(7)
        let kLeft = heldKeyCodes.contains(123) || heldKeyCodes.contains(0) || heldKeyCodes.contains(6) || capsHeld
        let kRight = heldKeyCodes.contains(124) || heldKeyCodes.contains(2) || heldKeyCodes.contains(7) || ctrlHeld
        // Arrow Up(126), W(13), Shift
        let kThrust = heldKeyCodes.contains(126) || heldKeyCodes.contains(13) || shiftHeld
        // Space(49), Return(36), Enter(76), J(38)
        let kFire = heldKeyCodes.contains(49) || heldKeyCodes.contains(36) || heldKeyCodes.contains(76) || heldKeyCodes.contains(38)
        // H(4), Arrow Down(125), S(1), Tab(48)
        let kHyper = heldKeyCodes.contains(4) || heldKeyCodes.contains(125) || heldKeyCodes.contains(1) || heldKeyCodes.contains(48)

        var state = InputState(
            rotateLeft: kLeft,
            rotateRight: kRight,
            thrust: kThrust,
            fire: kFire,
            hyperspace: kHyper
        )

        if controllerSession.isJoystickActive, let pad = controllerMonitor.extendedGamepad {
            let lx = pad.leftThumbstick.xAxis.value
            if lx < -0.35 || pad.dpad.left.isPressed { state.rotateLeft = true }
            if lx > 0.35 || pad.dpad.right.isPressed { state.rotateRight = true }
            if pad.rightTrigger.value > 0.25 || pad.leftTrigger.value > 0.25 { state.thrust = true }
            if padA(pad.buttonA.isPressed) || pad.rightShoulder.isPressed { state.fire = true }
            if pad.buttonX.isPressed || pad.leftShoulder.isPressed { state.hyperspace = true }
        }

        return state
    }

    func playHaptic(_ event: HapticEvent) {
        guard controllerSession.isJoystickActive else { return }
        switch event {
        case .fire:
            controllerMonitor.playKick(intensity: 0.22, sharpness: 0.85)
        case .hitMeteor:
            controllerMonitor.playRumble(impactIntensity: 0.55, impactSharpness: 0.7, continuousIntensity: 0.25, continuousSharpness: 0.4, duration: 0.14)
        case .hitSaucer:
            controllerMonitor.playRumble(impactIntensity: 0.75, impactSharpness: 0.9, continuousIntensity: 0.45, continuousSharpness: 0.5, duration: 0.24)
        case .shipExplode:
            controllerMonitor.playRumble(impactIntensity: 1.0, impactSharpness: 0.5, continuousIntensity: 0.85, continuousSharpness: 0.25, duration: 0.55, decayTail: true)
        case .extraShip:
            controllerMonitor.playKick(intensity: 0.45, sharpness: 0.95)
        case .hyperspace:
            controllerMonitor.playRumble(impactIntensity: 0.4, impactSharpness: 0.6, continuousIntensity: 0.3, continuousSharpness: 0.7, duration: 0.22)
        }
    }

    func updateLightBar(mode: GameMode, lives: Int, saucerActive: Bool) {
        guard controllerMonitor.hasController else { return }
        let rgb: SIMD3<Float>
        switch mode {
        case .title, .gameOver, .highScoreEntry:
            rgb = SIMD3<Float>(0.0, 0.75, 0.95) // BBC Cyan
        case .paused:
            rgb = SIMD3<Float>(0.95, 0.75, 0.05) // Amber
        case .playing:
            if saucerActive {
                rgb = SIMD3<Float>(1.0, 0.1, 0.75) // Magenta saucer alert
            } else if lives <= 0 {
                rgb = SIMD3<Float>(1.0, 0.15, 0.05) // Last ship red
            } else {
                rgb = SIMD3<Float>(0.95, 0.92, 0.05) // BBC Yellow ship
            }
        }
        controllerMonitor.setLightColor(rgb)
    }
}
