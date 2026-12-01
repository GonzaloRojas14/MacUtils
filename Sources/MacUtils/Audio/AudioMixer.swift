import AppKit
import CoreAudio
import Observation

/// Una app que usa audio, con el volumen que le pusiste.
struct AudioApp: Identifiable, Equatable {
    /// Ruta del .app: agrupa la app y sus procesos auxiliares.
    let id: String
    let name: String
    let icon: NSImage?
    let processes: [AudioObjectID]
    let playing: Bool
    var volume: Float = 1
    var muted = false
}

/// Volumen y silencio por app con los "process taps" de Core Audio (macOS 14.2+).
///
/// - Silenciar: un tap en modo `.muted` sobre los procesos de la app. No
///   procesa audio: no gasta nada.
/// - Bajar el volumen: un tap `.mutedWhenTapped` silencia el original y un
///   dispositivo agregado lo vuelve a reproducir multiplicado por el volumen.
///   Solo corre mientras esa app tenga entre 1 % y 99 %.
/// - Al 100 % no hay nada activo. Al salir de MacUtils, macOS deshace todo.
///
/// Pide el permiso de "grabación de audio del sistema": es como macOS llama a
/// interceptar audio. No se graba ni se guarda nada.
@MainActor
@Observable
final class AudioMixer {
    private(set) var apps: [AudioApp] = []

    /// Lo elegido por app (se mantiene si la app se cierra y vuelve a abrir,
    /// hasta que salgas de MacUtils).
    @ObservationIgnored private var choices: [String: (volume: Float, muted: Bool)] = [:]
    @ObservationIgnored private var taps: [String: AppTap] = [:]

    init() {
        // Eventos, no sondeo: solo despiertan si cambian los procesos con
        // audio o la salida (por ejemplo, al conectar auriculares).
        for selector in [kAudioHardwarePropertyProcessObjectList, kAudioHardwarePropertyDefaultOutputDevice] {
            var address = AudioObjectPropertyAddress(selector)
            AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    // Sin volúmenes cambiados no hay nada que mantener: la lista
                    // se actualiza recién al abrir la pestaña Sonido.
                    guard let self, !self.choices.isEmpty else { return }
                    self.refresh(rebuildAll: selector == kAudioHardwarePropertyDefaultOutputDevice)
                }
            }
        }
    }

    func setVolume(_ volume: Float, for app: AudioApp) {
        choices[app.id] = (volume, choices[app.id]?.muted ?? false)
        refresh()
    }

    func toggleMute(_ app: AudioApp) {
        choices[app.id] = (choices[app.id]?.volume ?? 1, !(choices[app.id]?.muted ?? false))
        refresh()
    }

    /// Relee qué apps tienen audio y aplica lo elegido.
    func refresh(rebuildAll: Bool = false) {
        var groups: [String: (app: NSRunningApplication, processes: [AudioObjectID], playing: Bool)] = [:]
        let running = Dictionary(NSWorkspace.shared.runningApplications.compactMap { app in
            app.bundleURL.map { ($0.path, app) }
        }, uniquingKeysWith: { first, _ in first })

        for process in Self.audioProcesses() {
            guard let pid: pid_t = Self.property(process, kAudioProcessPropertyPID),
                  let path = AppActivityReader.appPath(of: pid), let app = running[path] else { continue }
            let playing = (Self.property(process, kAudioProcessPropertyIsRunningOutput) as UInt32?) ?? 0 != 0
            var group = groups[path] ?? (app, [], false)
            group.processes.append(process)
            group.playing = group.playing || playing
            groups[path] = group
        }

        apps = groups.map { path, group in
            let choice = choices[path]
            return AudioApp(id: path, name: group.app.localizedName ?? "?", icon: group.app.icon,
                            processes: group.processes.sorted(), playing: group.playing,
                            volume: choice?.volume ?? 1, muted: choice?.muted ?? false)
        }
        .sorted { ($0.playing ? 0 : 1, $0.name) < ($1.playing ? 0 : 1, $1.name) }

        // Ajustar los taps a lo elegido.
        for app in apps {
            let mode = AppTap.Mode(volume: app.volume, muted: app.muted)
            if mode == nil {
                taps[app.id] = nil
            } else if let tap = taps[app.id], tap.processes == app.processes, tap.mode == mode, !rebuildAll {
                continue
            } else if let tap = taps[app.id], tap.processes == app.processes, !rebuildAll,
                      case .volume = tap.mode, case .volume(let volume) = mode {
                tap.setVolume(volume) // mismo tap, solo cambia el número
            } else {
                taps[app.id] = nil // destruir el anterior antes de crear el nuevo
                taps[app.id] = AppTap(processes: app.processes, mode: mode!)
            }
        }
        let active = Set(apps.map(\.id))
        taps = taps.filter { active.contains($0.key) }
    }

    // MARK: - Core Audio

    private static func audioProcesses() -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(kAudioHardwarePropertyProcessObjectList)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    nonisolated static func property<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> T? {
        var address = AudioObjectPropertyAddress(selector)
        var size = UInt32(MemoryLayout<T>.size)
        let value = UnsafeMutablePointer<T>.allocate(capacity: 1)
        defer { value.deallocate() }
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, value) == noErr else { return nil }
        return value.pointee
    }
}

/// El tap de una app. Al liberarse, deshace todo y el audio vuelve a la normalidad.
final class AppTap {
    enum Mode: Equatable {
        case mute
        case volume(Float)

        /// nil = 100 % sin silencio: no hace falta tap.
        init?(volume: Float, muted: Bool) {
            if muted || volume <= 0.005 { self = .mute }
            else if volume < 0.995 { self = .volume(volume) }
            else { return nil }
        }
    }

    let processes: [AudioObjectID]
    let mode: Mode
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    /// El hilo de audio lee este número; escribirlo desde la interfaz es seguro
    /// para un Float (en el peor caso, un buffer usa el valor anterior).
    private let gain = UnsafeMutablePointer<Float>.allocate(capacity: 1)

    init?(processes: [AudioObjectID], mode: Mode) {
        self.processes = processes
        self.mode = mode
        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        description.isPrivate = true
        switch mode {
        case .mute:
            description.muteBehavior = CATapMuteBehavior.muted
        case .volume(let volume):
            description.muteBehavior = CATapMuteBehavior.mutedWhenTapped
            gain.pointee = volume
        }
        guard AudioHardwareCreateProcessTap(description, &tapID) == noErr else { return nil }
        if case .volume = mode, !startPlayback(tapUID: description.uuid.uuidString) { return nil }
    }

    func setVolume(_ volume: Float) {
        gain.pointee = volume
    }

    /// Dispositivo agregado = salida actual + el tap. El bloque de audio copia
    /// lo que entra del tap a la salida, multiplicado por el volumen.
    private func startPlayback(tapUID: String) -> Bool {
        guard let output: AudioObjectID = AudioMixer.property(AudioObjectID(kAudioObjectSystemObject),
                                                               kAudioHardwarePropertyDefaultOutputDevice),
              let outputUID: CFString = AudioMixer.property(output, kAudioDevicePropertyDeviceUID) else { return false }
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "MacUtils",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID as String,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID as String]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: tapUID, kAudioSubTapDriftCompensationKey: true]],
        ]
        guard AudioHardwareCreateAggregateDevice(description as CFDictionary, &deviceID) == noErr else { return false }

        let gain = self.gain
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, nil) { _, input, _, output, _ in
            let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
            let outputs = UnsafeMutableAudioBufferListPointer(output)
            // El tap es la última entrada (van después de las de la salida).
            guard let source = inputs.last, let samples = source.mData?.assumingMemoryBound(to: Float.self) else { return }
            let volume = gain.pointee
            for buffer in outputs {
                guard let destination = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                let count = Int(min(buffer.mDataByteSize, source.mDataByteSize)) / MemoryLayout<Float>.size
                for i in 0..<count { destination[i] = samples[i] * volume }
            }
        }
        guard status == noErr, let procID else { return false }
        return AudioDeviceStart(deviceID, procID) == noErr
    }

    deinit {
        if let procID {
            AudioDeviceStop(deviceID, procID)
            AudioDeviceDestroyIOProcID(deviceID, procID)
        }
        if deviceID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(deviceID) }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        gain.deallocate()
    }
}

private extension AudioObjectPropertyAddress {
    init(_ selector: AudioObjectPropertySelector) {
        self.init(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }
}
