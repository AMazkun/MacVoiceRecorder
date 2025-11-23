//
//  RecordingControlsView.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import SwiftUI

struct RecordingControlsView: View {
    @EnvironmentObject var viewModel: AudioRecorderViewModel
    
    var stateAnimationVisibility: CGFloat {
        //print("statusAnimationVisibility: \(audioManager.status)")
        switch viewModel.recordingState {
        case .paused:    return 0.8
        case .recording: return 1.0
        default:         return 0.0
        }
    }
    
    var stateColor: Color {
        switch viewModel.recordingState {
        case .stopped: return colorStop
        case .recording: return colorRecord
        case .paused: return colorPause
        case .playback: return colorPlay
        }
    }
    var body: some View {
        VStack(spacing: 20) {
            // Recording Controls
            // Status Indicator
            HStack(spacing: 12) {
                let isAnimated = viewModel.recordingState == .stopped ? Animation.default : Animation.easeInOut(duration: 0.8).repeatForever(autoreverses: true)
                Circle()
                    .fill(stateColor)
                    .frame(width: 12, height: 12)
                //.opacity(statusAnimationVisibility)
                    .animation(isAnimated, value: viewModel.recordingState)
                
                Text(viewModel.recordingState.text)
                    .font(.headline)
                    .foregroundColor(.secondary)
            }
            
            // Audio Source Picker
            Picker("Source", selection: $viewModel.selectedSource) {
                Text("Microphone").tag(AudioSource.microphone)
                Text("System Mic").tag(AudioSource.systemMicrophone)
                Text("System Speaker").tag(AudioSource.systemSpeaker)
            }
            .pickerStyle(.segmented)
            .frame(width: 250)
            .disabled(viewModel.recordingState != .stopped)
            
            Text(formatDuration(viewModel.recordingDuration))
                .font(.system(size: 48, weight: .light, design: .monospaced))
                .foregroundColor(.primary)
            
            // Audio Visualization
            AudioVisualizerView(level: viewModel.audioLevel, isRecording: viewModel.recordingState == .recording)
                .frame(height: 60)
                .padding(.horizontal, 40)
            

            // Control Buttons
            HStack(spacing: 16) {
                if [.playback, .stopped].contains(viewModel.recordingState) {
                    let disabled = viewModel.recordingState == .playback || !viewModel.permissionGranted
                    Button(action: viewModel.startRecording) {
                        Label("Start Recording", systemImage: "record.circle.fill")
                            .frame(width: 160)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(disabled)
                } else {
                    let paused = viewModel.recordingState == .paused
                    Button(action: {
                        if paused {
                            viewModel.resumeRecording()
                        } else {
                            viewModel.pauseRecording()
                        }
                    }) {
                        Label(paused ? "Resume" : "Pause",
                              systemImage: paused ? "play.circle.fill" : "pause.circle.fill")
                        .frame(width: 120)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    
                    Button {
                        Task {
                            await viewModel.stopRecording()
                        }
                    } label : {
                        Label("Stop", systemImage: "stop.circle.fill")
                            .frame(width: 120)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
                }
            }
        }
        .padding(30)
        .frame(maxWidth: .infinity)
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) / 60 % 60
        let seconds = Int(duration) % 60
        
        if hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
}
