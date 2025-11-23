//
//  RecordingSevice.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import Foundation
import AVFoundation
import ScreenCaptureKit

// MARK: - Services
protocol AudioRecordingServiceProtocol {
    func checkPermission() -> Bool
    func requestPermission(completion: @escaping (Bool) -> Void)
    func startRecording(source: AudioSource) throws -> URL
    func stopRecording() async throws-> RecordingInfo
    func pauseRecording()
    func resumeRecording()
    var audioLevelPublisher: ((Float) -> Void)? { get set }
}


class AudioRecordingService: NSObject, AudioRecordingServiceProtocol, AVAudioRecorderDelegate {
    private var audioRecorder: AVAudioRecorder?
    private var systemRecorder: SystemAudioRecorder?
    private var levelTimer: Timer?
    private var screenCaptureEngine: SCStreamOutput?
    private var screenCaptureFileURL: URL? = nil
    private var currentSource: AudioSource = .microphone
    private var maximumLevel: Float = 0.0
    
    var onRecordingFinished: ((Bool) -> Void)?
    var audioLevelPublisher: ((Float) -> Void)?
    
    func checkPermission() -> Bool {
        return AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }
    
    func requestPermission(completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio, completionHandler: completion)
    }
    
    func startRecording(source: AudioSource) throws -> URL {
        currentSource = source
        
        let fileName = "Recording_\(Date().timeIntervalSince1970).m4a"
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let audioFilename = documentsPath.appendingPathComponent(fileName)
        
        if source == .microphone {
            try startMicrophoneRecording(url: audioFilename)
        } else {
            try startSystemAudioRecording(url: audioFilename)
        }
        
        return audioFilename
    }
    
    private func startMicrophoneRecording(url: URL) throws {
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 2,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]
        
        startMicrophoneLevelMonitoring()
        audioRecorder = try AVAudioRecorder(url: url, settings: settings)
        audioRecorder?.delegate = self
        audioRecorder?.isMeteringEnabled = true
        audioRecorder?.record()
    }
    
    private func systemLevelMonitoring(_ sampleBuffer: CMSampleBuffer) {
        let data = CMSampleBufferGetDataBuffer(sampleBuffer)
        guard let blockBuffer = data else { return }
    
        var lengthAtOffset = 0
        var totalLength = 0
        var dataPointer: UnsafeMutablePointer<Int8>?

        CMBlockBufferGetDataPointer(blockBuffer,
                                    atOffset: 0,
                                    lengthAtOffsetOut: &lengthAtOffset,
                                    totalLengthOut: &totalLength,
                                    dataPointerOut: &dataPointer)

        let sampleCount = totalLength / MemoryLayout<Float>.size
        let samples = dataPointer!.withMemoryRebound(to: Float.self, capacity: sampleCount) {
            Array(UnsafeBufferPointer(start: $0, count: sampleCount))
        }

        let rms = sqrt(samples.map { $0 * $0 }.reduce(0, +) / Float(sampleCount))
        self.maximumLevel = max(self.maximumLevel, rms)
        // Нормалізуємо та ампліфікуємо (0.0 до 1.0)
        
        let level = (maximumLevel == 0) ? 0.05 : rms / maximumLevel
        
        DispatchQueue.main.async {
            self.audioLevelPublisher?(level)
        }
    }
    
    
    private func startSystemAudioRecording(url: URL) throws {
        let source = (self.currentSource == .systemSpeaker) ? SystemAudioRecorderSource.speakers : SystemAudioRecorderSource.microphone
        self.systemRecorder = SystemAudioRecorder(outputURL: url, postProcessing: systemLevelMonitoring, audioSource: source)
        self.screenCaptureFileURL = url
        Task {
            do {
                try await systemRecorder?.startCapture()
                print("Recording system audio...")
            } catch {
                print("Error: \(error)")
            }
        }
    }
    
    func audioDuration(url: URL) async -> TimeInterval? {
        let asset = AVURLAsset(url: url)
        do {
            let tracks = try await asset.load(.tracks)
            
            if let track = tracks.first {
                let formats = try await track.load(.formatDescriptions)
                
                for fd in formats {
                    let desc = fd  // already CMFormatDescription
                    
                    if let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(desc) {
                        print("Sample Rate:", asbd.pointee.mSampleRate)
                        print("Channels:", asbd.pointee.mChannelsPerFrame)
                        print("Format ID:", asbd.pointee.mFormatID)
                    }
                }
            }
            
            let time = try await asset.load(.duration)
            
            if time == .invalid || time == .indefinite {
                return nil
            }
            
            return CMTimeGetSeconds(time)
        } catch {
            print("Failed to load duration async: \(error)")
            return nil
        }
    }
    
    func stopRecording() async throws -> RecordingInfo {
        stopMicrophoneLevelMonitoring()
        
        if currentSource == .microphone {
            guard let recorder = audioRecorder else {
                throw NSError(domain: "AudioRecordingService", code: 1)
            }
            
            recorder.stop()
            try await Task.sleep(for: .milliseconds(150))
            
            let url = recorder.url
            
            // duration from recorder if available, else from file
            let duration = await audioDuration(url: url) ?? recorder.currentTime
            let fileSize = getFileSize(url: url)
            
            audioRecorder = nil
            
            return RecordingInfo(url: url, duration: duration, fileSize: fileSize)
        } else {
            
            guard let url = screenCaptureFileURL as URL? else {
                fatalError("screenCaptureFileURL is nil")
            }
            
            await systemRecorder?.stopCapture()
            print("Finished recording system audio.")
            try await Task.sleep(for: .milliseconds(250))
            
            // duration from recorder if available, else from file
            let duration = await audioDuration(url: url) ?? 0
            let fileSize = getFileSize(url: url)

            systemRecorder = nil
            return RecordingInfo(url: url, duration: duration, fileSize: fileSize)
        }
    }
    
    func pauseRecording() {
        if currentSource == .microphone {
            stopMicrophoneLevelMonitoring()
            audioRecorder?.pause()
        } else {
            systemRecorder?.pause();
        }
    }
    
    func resumeRecording() {
        if currentSource == .microphone {
            startMicrophoneLevelMonitoring()
            audioRecorder?.record()
        } else {
            systemRecorder?.resume()
        }
    }
    
    private func startMicrophoneLevelMonitoring() {
        levelTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { _ in
            self.audioRecorder?.updateMeters()
            let level = self.audioRecorder?.averagePower(forChannel: 0) ?? -160
            let normalizedLevel = self.normalizeLevel(level)
            self.audioLevelPublisher?(normalizedLevel)
            print("Ticket level: \(normalizedLevel)")
        }
    }
    
    
    private func stopMicrophoneLevelMonitoring() {
        levelTimer?.invalidate()
        levelTimer = nil
        audioLevelPublisher?(0)
    }
    
    private func normalizeLevel(_ level: Float) -> Float {
        // level приходить в decibels (зазвичай від -160 до 0)
        let minDb: Float = -60  // Мінімальний поріг (тиша)
        let maxDb: Float = 10    // Максимальний рівень (0 dB)
        
        // Обмежуємо значення в межах min-max
        let clampedLevel = max(minDb, min(maxDb, level))
        
        // Лінійна нормалізація від 0.0 до 1.0
        var normalized = (clampedLevel - minDb) / (maxDb - minDb)
        if normalized == maximumLevel { normalized += 0.001 }
        maximumLevel = normalized
        
        // Застосовуємо power curve для більш природного відображення
        // Людське вухо сприймає звук логарифмічно
        return pow(normalized, 0.5)  // sqrt для плавнішої кривої
    }
    
    private func getFileSize(url: URL) -> Int64 {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            return attributes[.size] as? Int64 ?? 0
        } catch {
            return 0
        }
    }
    
    func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        onRecordingFinished?(flag)
    }
}
