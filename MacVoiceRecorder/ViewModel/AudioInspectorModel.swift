//
//  AudioInspectorModel.swift
//  MacVoiceRecorder
//
//  Created by admin on 23.11.2025.
//

import SwiftUI
import AVFoundation
import CoreAudio
import Combine

// MARK: - AudioInspector

final class AudioInspector {
    struct AudioInfo {
        let deviceID: AudioObjectID
        let sampleRate: Double
        let channels: Int
        let formatID: AudioFormatID
        let formatDescription: String
    }

    func inspectBuiltInMic() throws -> AudioInfo {
        var deviceID = AudioObjectID(0)
        var size = UInt32(MemoryLayout.size(ofValue: deviceID))
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID)
        guard status == noErr else { throw NSError(domain: "AudioInspector", code: Int(status)) }

        // Sample Rate
        var sampleRate: Double = 0
        size = UInt32(MemoryLayout.size(ofValue: sampleRate))
        addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &sampleRate)

        // Channels
        var channels: UInt32 = 0
        size = UInt32(MemoryLayout.size(ofValue: channels))
        addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        AudioObjectGetPropertyDataSize(deviceID, &addr, 0, nil, &dataSize)
        let bufferListPointer = UnsafeMutablePointer<AudioBufferList>.allocate(capacity: Int(dataSize))
        defer { bufferListPointer.deallocate() }

        AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &dataSize, bufferListPointer)

        let ablPointer = UnsafeMutableAudioBufferListPointer(bufferListPointer)
        for buffer in ablPointer {
            channels += buffer.mNumberChannels
        }
        
        return AudioInfo(
            deviceID: deviceID,
            sampleRate: sampleRate,
            channels: Int(channels),
            formatID: kAudioFormatLinearPCM,
            formatDescription: "Linear PCM, 16-bit, signed integer, packed"
        )
    }
}

// MARK: - AudioInspectorModel (ObservableObject)

@MainActor
final class AudioInspectorModel: ObservableObject {
    @Published var deviceID: AudioObjectID = 0
    @Published var sampleRate: Double = 0
    @Published var channels: Int = 0
    @Published var formatID: String = ""
    @Published var isRunning: Bool = false
    @Published var lastError: String?

    private let inspector = AudioInspector()
    private var timer: Timer?

    func startMonitoring(interval: TimeInterval = 0.5) {
        stopMonitoring()

        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { await self?.refresh() }
        }
        RunLoop.main.add(timer!, forMode: .common)
        Task { await refresh() }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    private func refresh() async {
        do {
            let info = try inspector.inspectBuiltInMic()
            sampleRate = info.sampleRate
            channels = info.channels
            formatID = info.formatDescription
            isRunning = true
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            isRunning = false
        }
    }
}
