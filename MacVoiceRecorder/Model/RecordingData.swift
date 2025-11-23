//
//  RecordingData.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import Foundation

enum RecorderStatus: Error, LocalizedError, Equatable {
    case noInitialization
    case unknown
    case success
    case recordingFailed(String)
    case playingFailed(String)
    case noMicrophonePermission
    case microphonePernitionNotGranted
    case permissionDenied
    case permissionRestricted
    case noDevice
    case audioSessionError
    case noAudioData
    
    var text: LocalizedStringResource {
        switch self {
        case .recordingFailed(let msg):
            return "Recording failed with \(msg)"
        case .playingFailed(let msg):
            return "Playback failed with \(msg)"
        case .noMicrophonePermission:
            return "No microphone permission. Please enable it in System Preferences."
        case .microphonePernitionNotGranted:
            return "Microphone permission not granted"
        case .permissionDenied:
            return "Microphone access denied. Please enable it in System Preferences > Security & Privacy > Microphone."
        case .permissionRestricted:
            return "Microphone access restricted. Please enable it in System Preferences > Security & Privacy > Microphone."
        case .noDevice:
            return "No audio device available"
        case .audioSessionError:
            return "Audio session encountered an error"
        case .noAudioData:
            return "No audio data available"
        case .unknown:
            return "An unknown error occurred"
        case .success:
            return "Success"
        case .noInitialization:
            return "Not initialized"
        }
    }
    var showError: Bool {
        switch self {
        case .success, .noInitialization, .noMicrophonePermission:
            return false
        default:
            return true
        }
    }

    var alertTitle: String {
        switch self {
        case .success, .noInitialization:
            return "Information"
        case .noMicrophonePermission:
            return "Permission Required"
        default:
            return "Error"
        }
    }
    

}

enum RecordingState: Equatable {
    case recording
    case paused
    case stopped
    case playback

    var text: String {
        switch self {
        case .paused:    return "Paused"
        case .recording: return "Recording"
        case .playback:  return "Playback"
        default:         return "Stopped"
        }
    }
}

struct RecordingInfo {
    let url: URL
    let duration: TimeInterval
    let fileSize: Int64
}


enum AudioSource : Equatable {
    case microphone
    case systemSpeaker
    case systemMicrophone
}
