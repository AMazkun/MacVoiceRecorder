//
//  SystemAudioRecorder.swift
//  SysAudioRec
//
//  Created by admin on 23.11.2025.
//

import ScreenCaptureKit
import AVFoundation

enum SystemAudioRecorderSource: Error {
    case microphone
    case speakers
}

class SystemAudioRecorder: NSObject {
    private var stream: SCStream?
    private var audioQueue: DispatchQueue?
    private var assetWriter: AVAssetWriter?
    private var audioInput: AVAssetWriterInput?
    private var fileURL: URL?
    private var sessionStarted = false
    private var isWriterReady = AtomicBool(false)
    private var audioConverter: AVAudioConverter?
    private var outputFormat: AVAudioFormat?
    private var source: SystemAudioRecorderSource = .speakers
    private var bypassAudioProcessing: Bool = false
    
    private var bufferPostProcessing: ((CMSampleBuffer) -> Void)? = nil
    
    init(outputURL: URL?, postProcessing: @escaping (CMSampleBuffer) -> Void, audioSource: SystemAudioRecorderSource = .speakers) {
        self.fileURL = outputURL
        self.source = audioSource
        self.bufferPostProcessing = postProcessing
    }
    
    func resume() {
        bypassAudioProcessing = false
    }
    
    func pause() {
        bypassAudioProcessing = true
    }
    
    func startCapture() async throws {
        guard let fileURL = fileURL else {
            throw NSError(domain: "SystemAudioRecorder", code: -3,
                          userInfo: [NSLocalizedDescriptionKey: "Output URL is not set"])
        }

        // 0. Check screen recording permission
        guard CGPreflightScreenCaptureAccess() else {
            // Request permission if not granted
            let granted = CGRequestScreenCaptureAccess()
            if !granted {
                throw NSError(domain: "SystemAudioRecorder", code: -4,
                              userInfo: [NSLocalizedDescriptionKey: "Screen recording permission not granted. Please enable it in System Settings > Privacy & Security > Screen Recording"])
            }
            return
        }
        
        // 1. Remove existing file if needed
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try? FileManager.default.removeItem(at: fileURL)
        }
        
        // 2. Prepare AVAssetWriter
        assetWriter = try AVAssetWriter(outputURL: fileURL, fileType: .m4a)
        
        // AAC audio settings
        let audioSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVNumberOfChannelsKey: 2,
            AVSampleRateKey: 44100,
            AVEncoderBitRateKey: 192_000
        ]
        
        audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
        audioInput?.expectsMediaDataInRealTime = true
        
        if let audioInput = audioInput, assetWriter?.canAdd(audioInput) == true {
            assetWriter?.add(audioInput)
        }
        
        // 2. Select display (needed even if only audio)
        let availableContent = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let display = availableContent.displays.first else {
            throw NSError(domain: "SystemAudioRecorder", code: -1, userInfo: [NSLocalizedDescriptionKey: "No display found"])
        }
        
        print("Selected display: \(display.displayID)")
        
        // 3. Configure stream
        let config = SCStreamConfiguration()
        
        switch source {
        case .microphone:
            config.capturesAudio = false
            config.captureMicrophone = true // Системне аудіо + мікрофон
        case .speakers:
            config.capturesAudio = true
            config.captureMicrophone = false // Системне аудіо + мікрофон
        }
        
        config.sampleRate = 44100
        config.channelCount = 2
        
        // Відео не потрібне, але треба встановити мінімальні параметри
        config.width = 100
        config.height = 100
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        config.queueDepth = 5
        
        print("Stream config: audio=\(config.capturesAudio), mic=\(config.captureMicrophone)")
        
        stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []),
                          configuration: config,
                          delegate: self)
        
        guard stream != nil else {
            throw NSError(domain: "SystemAudioRecorder", code: -5,
                          userInfo: [NSLocalizedDescriptionKey: "Failed to create SCStream"])
        }
        
        // 4. Add audio output handler
        audioQueue = DispatchQueue(label: "SystemAudioQueue", qos: .userInitiated)
        
        // Додаємо обробник для системного аудіо
        try stream?.addStreamOutput(self,
                                    type: .audio,
                                    sampleHandlerQueue: audioQueue!)
        
        // Додаємо обробник для мікрофона
        try stream?.addStreamOutput(self,
                                    type: .microphone,
                                    sampleHandlerQueue: audioQueue!)
        
        // Додаємо обробник для відео (щоб не було помилок)
        try stream?.addStreamOutput(self,
                                    type: .screen,
                                    sampleHandlerQueue: audioQueue!)
        
        print("Added audio, microphone and screen stream outputs")
        
        // 5. Start writing BEFORE capture
        guard assetWriter?.startWriting() == true else {
            throw NSError(domain: "SystemAudioRecorder", code: -2,
                          userInfo: [NSLocalizedDescriptionKey: "Failed to start writing"])
        }
        
        isWriterReady.value = true
        
        // 6. Start capture
        print("Starting stream capture...")
        do {
            try await stream?.startCapture()
            print("✅ Stream capture started successfully")
        } catch {
            print("❌ Failed to start capture: \(error)")
            throw error
        }
    }
    
    func audioDuration() async -> TimeInterval? {
        guard let fileURL = fileURL else {
            print("Output URL is not set")
            return nil
        }
        
        let asset = AVURLAsset(url: fileURL)
        do {
            let time = try await asset.load(.duration)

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
            
            
            if time == .invalid || time == .indefinite {
                return nil
            }
            
            return CMTimeGetSeconds(time)
        } catch {
            print("Failed to load duration async: \(error)")
            return nil
        }
    }
    
    func stopCapture() async {
        do {
            try await stream?.stopCapture()
            audioInput?.markAsFinished()
            
            await assetWriter?.finishWriting()
            
            if let error = assetWriter?.error {
                print("AssetWriter error: \(error)")
            } else if let fileURL = fileURL {
                print("Finished writing audio to \(fileURL)")
            }
        } catch {
            print("Failed to stop capture: \(error)")
        }
    }
    
    deinit {
        stream = nil
        audioQueue = nil
    }
}

// MARK: - SCStreamOutput
extension SystemAudioRecorder: SCStreamOutput {
    func stream(_ stream: SCStream,
                didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        
        if bypassAudioProcessing {return}
        
        // Обробляємо тільки аудіо (системне аудіо + мікрофон змішуються в .audio)
        switch type {
        case .audio:
            bufferPostProcessing?(sampleBuffer) // signal postproccessing
            handleAudioBuffer(sampleBuffer)
            //return
        case .microphone:
            // Мікрофон також записується в основний аудіо трек
            bufferPostProcessing?(sampleBuffer) // signal postproccessing
            handleAudioBuffer(sampleBuffer)
            return
        case .screen:
            // Відео ігноруємо
            return
        @unknown default:
            return
        }
    }
    
    private func handleAudioBuffer(_ sampleBuffer: CMSampleBuffer) {
        guard isWriterReady.value else {
            return
        }
        
        guard let audioInput = audioInput,
              audioInput.isReadyForMoreMediaData else { return }
        
        // Стартуємо сесію при першому семплі
        if !sessionStarted {
            let timestamp = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            assetWriter?.startSession(atSourceTime: timestamp)
            sessionStarted = true
            print("Session started at: \(timestamp.seconds)")
        }
        
        // Конвертуємо та додаємо буфер
        audioInput.append(sampleBuffer)
    }
    
}

// MARK: - SCStreamDelegate
extension SystemAudioRecorder: SCStreamDelegate {
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        print("Stream stopped with error: \(error.localizedDescription)")
    }
}

// MARK: - AtomicBool helper
private class AtomicBool {
    private var _value: Bool
    private let lock = NSLock()
    
    init(_ value: Bool) {
        self._value = value
    }
    
    var value: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _value
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            _value = newValue
        }
    }
}
