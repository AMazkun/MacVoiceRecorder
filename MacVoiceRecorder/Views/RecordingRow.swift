//
//  RecordingRow.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import SwiftUI

struct RecordingRow: View {
    let recordingID: Recording.ID
    @EnvironmentObject var viewModel: AudioRecorderViewModel

    var isCurrentlyPlaying: Bool {
        guard let recording = viewModel.recordings.first(where: {$0.id == recordingID}) else {
            return false
        }
        return viewModel.currentPlayingURL?.path == recording.filePath
    }
    
    var remainingTime: TimeInterval {
        guard isCurrentlyPlaying else { return 0 }
        return viewModel.playbackDuration - viewModel.playbackCurrentTime
    }
    
    var body: some View {
        if let recording = viewModel.recordings.first(where: {$0.id == recordingID}) {
            HStack(spacing: 12) {
                Button(action: {
                    let url = URL(fileURLWithPath: recording.filePath)
                    if viewModel.isPlaying(url: url) {
                        viewModel.stopPlayback()
                    } else {
                        if recording.fileSize > 0 {
                            viewModel.playRecording(at: url)
                        }
                    }
                }) {
                    Image(systemName: viewModel.isPlaying(url: URL(fileURLWithPath: recording.filePath)) ? "stop.circle.fill" : "play.circle.fill")
                        .font(.title2)
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(formatDate(recording.timestamp))
                        .font(.headline)
                    
                    HStack(spacing: 12) {
                        if isCurrentlyPlaying {
                            Label(formatDuration(remainingTime), systemImage: "clock")
                                .foregroundColor(.accentColor)
                        } else {
                            Label(formatDuration(recording.duration), systemImage: "clock")
                        }
                        Label(formatFileSize(recording.fileSize), systemImage: "doc")
                        Label(recording.format, systemImage: "waveform")
                    }
                    .font(.caption)
                    .foregroundColor(isCurrentlyPlaying ? .accentColor : .secondary)
                }
                
                Spacer()
                
                Button(action: {
                    shareAudio()
                }) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .padding()
            }
        } else {
            EmptyView()
        }
            
    }
    
    func shareAudio() {
        guard let recording = viewModel.recordings.first(where: {$0.id == recordingID}), let url = URL(string: recording.filePath) else {
            return
        }
        let picker = NSSharingServicePicker(items: [url])
           if let window = NSApp.keyWindow,
              let contentView = window.contentView {
               picker.show(relativeTo: .zero, of: contentView, preferredEdge: .minY)
           }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    private func formatFileSize(_ size: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }
}
