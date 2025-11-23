//
//  RecordingsListView.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import SwiftUI

struct RecordingsListView: View {
    @EnvironmentObject var viewModel: AudioRecorderViewModel
    @State private var selectedRecordingId: Recording.ID? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Previous Recordings")
                .font(.headline)
                .padding(.horizontal)
                .padding(.top, 12)
            
            if viewModel.recordings.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                        .opacity(0.3)
                    Text("No recordings yet")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let recordIds = viewModel.recordings.map{$0.id}
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(recordIds, id: \.self) { id in
                            RecordingRow(recordingID: id)
                                .padding(.vertical, 8)
                                .padding(.horizontal)
                                .background(selectedRecordingId == id ? Color.accentColor.opacity(0.2) : Color.clear)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    selectedRecordingId = id
                                }
                                .contextMenu {
                                    if let selected = selectedRecordingId{
                                        Button("Delete") {
                                            Task { await viewModel.deleteRecording(selected) }
                                            if selected == id { selectedRecordingId = nil }
                                        }
                                    }
                                }
                            if let lastID = viewModel.recordings.last?.id, id != lastID {
                                Divider()
                            }
                        }
                    }
                }
                .focusable()
                .focusEffectDisabled()
                .padding(4)
                .onDeleteCommand {
                    if let selected = selectedRecordingId {
                        Task { await viewModel.deleteRecording(selected) }
                        selectedRecordingId = nil
                    }
                }
            }
            
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
