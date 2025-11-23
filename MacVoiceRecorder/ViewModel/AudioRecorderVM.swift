//
//  AudioRecorderVM.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import Foundation
import Combine
import AVFoundation
import AppKit

// MARK: - ViewModel
class AudioRecorderViewModel: ObservableObject {
    // Published Properties
    @Published var recordings: [Recording] = []
    @Published var recordingState: RecordingState = .stopped
    @Published var recordingDuration: TimeInterval = 0
    @Published var permissionGranted = false
    @Published var recorderStatus: RecorderStatus = .noInitialization
    @Published var currentPlayingURL: URL?
    @Published var playbackCurrentTime: TimeInterval = 0
    @Published var playbackDuration: TimeInterval = 0
    @Published var audioLevel: Float = 0
    @Published var selectedSource: AudioSource = .microphone
    
    // Services
    private let recordingService: AudioRecordingServiceProtocol
    private let playbackService: AudioPlaybackServiceProtocol
    private let persistenceController: PersistenceController
    private let context : NSManagedObjectContext
    
    // Private Properties
    private var recordingTimer: Timer?
    private var recordingStartTime: Date?
    private var pausedDuration: TimeInterval = 0
    private var currentRecordingURL: URL?
    
    
    init(
        recordingService: AudioRecordingServiceProtocol = AudioRecordingService(),
        playbackService: AudioPlaybackServiceProtocol = AudioPlaybackService(),
        persistenceController: PersistenceController = .shared
    ) {
        self.recordingService = recordingService
        self.playbackService = playbackService
        self.persistenceController = persistenceController
        self.context = persistenceController.container.viewContext
        
        Task { await self.fetchRecordings() }
        setupServices()
        checkMicrophonePermission()
    }
    
    private func setupServices() {
        if let recordingService = recordingService as? AudioRecordingService {
            recordingService.onRecordingFinished = { [weak self] success in
                if !success {
                    DispatchQueue.main.async {
                        self?.recorderStatus = .recordingFailed("Setup Services")
                    }
                }
            }
            
            recordingService.audioLevelPublisher = { [weak self] level in
                DispatchQueue.main.async {
                    self?.audioLevel = level
                }
            }
        }
        
        if let playbackService = playbackService as? AudioPlaybackService {
            playbackService.onPlaybackFinished = { [weak self] in
                DispatchQueue.main.async {
                    self?.currentPlayingURL = nil
                    self?.playbackCurrentTime = 0
                    self?.playbackDuration = 0
                    self?.recordingState = .stopped
                }
            }
            
            playbackService.onTimeUpdate = { [weak self] currentTime, duration in
                DispatchQueue.main.async {
                    self?.playbackCurrentTime = currentTime
                    self?.playbackDuration = duration
                }
            }
        }
    }
    
    // MARK: - Permission
    func checkMicrophonePermission() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            permissionGranted = true
        case .notDetermined:
            recordingService.requestPermission { [weak self] granted in
                DispatchQueue.main.async {
                    self?.permissionGranted = granted
                    if !granted {
                        self?.recorderStatus = .noMicrophonePermission
                        self?.openSystemSettings()
                    }
                }
            }
        case .denied:
            permissionGranted = false
            recorderStatus = .permissionDenied
            openSystemSettings()
        case .restricted:
            permissionGranted = false
            recorderStatus = .permissionRestricted
            openSystemSettings()
        @unknown default:
            permissionGranted = false
        }
    }
    
    func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }
    
    func requestMicrophonePermissionAndOpenSettings() {
        recordingService.requestPermission { [weak self] granted in
            DispatchQueue.main.async {
                self?.permissionGranted = granted
                self?.openSystemSettings()
            }
        }
    }
    
    // MARK: - Recording
    func startRecording() {
        guard permissionGranted else {
            recorderStatus = .recordingFailed("Failed to start recording")
            openSystemSettings()
            return
        }
        
        do {
            currentRecordingURL = try recordingService.startRecording(source: selectedSource)
            recordingState = .recording
            recordingStartTime = Date()
            pausedDuration = 0
            recordingDuration = 0
            startRecordingTimer()
        } catch {
            recorderStatus = .recordingFailed(error.localizedDescription)
        }
    }
    
    @MainActor
    func stopRecording() async {
        guard let url = currentRecordingURL else {
            recorderStatus = .recordingFailed("Failed recording URL \(currentRecordingURL?.path ?? "nil")")
            return
        }
        
        do {
            // 1. stop audio recording (async)
            let info = try await recordingService.stopRecording()
            
            stopRecordingTimer()

            // 2. Insert new CoreData entity in background
            await context.perform {
                let newRecording = Recording(context: self.context)
                newRecording.id = UUID()
                newRecording.timestamp = Date()
                newRecording.duration = info.duration
                newRecording.fileSize = info.fileSize
                newRecording.filePath = url.path
                newRecording.format = "M4A"
            }

            // 3. Save to persistent store (async)
            await commit()
            
            // 4. Update UI
            recordingState = .stopped
            recordingDuration = 0
            pausedDuration = 0
            currentRecordingURL = nil
            
        } catch {
            recorderStatus = .recordingFailed(error.localizedDescription)
        }
    }

    func pauseRecording() {
        guard recordingState == .recording else { return }
        recordingService.pauseRecording()
        recordingState = .paused
        stopRecordingTimer()
    }
    
    func resumeRecording() {
        guard recordingState == .paused else { return }
        recordingService.resumeRecording()
        recordingState = .recording
        
        // Оновлюємо час старту, щоб продовжити з поточної тривалості
        recordingStartTime = Date().addingTimeInterval(-recordingDuration)
        
        startRecordingTimer()
    }
    
    private func startRecordingTimer() {
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let startTime = self.recordingStartTime else { return }
            self.recordingDuration = Date().timeIntervalSince(startTime)
        }
    }
    
    private func stopRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
    }
    
    // MARK: - Playback
    func playRecording(at url: URL) {
        do {
            recordingState = .playback
            try playbackService.play(url: url)
            currentPlayingURL = url
        } catch {
            recordingState = .stopped
            recorderStatus = .playingFailed(error.localizedDescription)
        }
    }
    
    func stopPlayback() {
        playbackService.stop()
        currentPlayingURL = nil
        playbackCurrentTime = 0
        playbackDuration = 0
        recordingState = .stopped
    }
    
    func isPlaying(url: URL) -> Bool {
        if playbackService.isPlaying(url: url) {
            return true
        }
        
        return false
    }
    
    // MARK: - Data Management
    func fetchRecordings() async {
        do {
            let fetched = try await context.perform {
                let sort = NSSortDescriptor(keyPath: \Recording.timestamp, ascending: false)
                let request: NSFetchRequest<Recording> = Recording.fetchRequest()
                request.sortDescriptors = [sort]
                return try self.context.fetch(request)
            }

            self.recordings = fetched
        } catch {
            print("Fetch error: \(error)")
        }
    }
    
    func deleteRecording(_ recording: Recording?) async {
        guard let recording else { return }
        let id = recording.objectID

        // Delete file on disk — this is synchronous, but lightweight
        let fileURL = URL(fileURLWithPath: recording.filePath)
        try? FileManager.default.removeItem(at: fileURL)

        await context.perform {
            if let object = try? self.context.existingObject(with: id) {
                self.context.delete(object)
            }
        }

        await commit()
    }
    
    func deleteRecording(_ recordingID: Recording.ID?) async {
        guard let recordingID else { return }

        // знаходимо запис у масиві (UI)
        guard let recording = recordings.first(where: { $0.id == recordingID }) else { return }

        let id = recording.objectID
        let filePath = recording.filePath        // Sendable

        // delete file
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: filePath))

        await context.perform {
            if let object = try? self.context.existingObject(with: id) {
                self.context.delete(object)
            }
        }

        await commit()
    }
    
    func commit() async {
        await persistenceController.saveAsync()
        await fetchRecordings()
    }
}
