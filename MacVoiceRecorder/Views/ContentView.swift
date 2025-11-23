//
//  ContentView.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import SwiftUI

// MARK: - Views
struct ContentView: View {
    @EnvironmentObject private var viewModel  : AudioRecorderViewModel
    
    @ViewBuilder

    var AlertBody: some View {
        if  [.permissionDenied, .permissionRestricted].contains(viewModel.recorderStatus) {
            Button("Open Settings") {
                viewModel.openSystemSettings()
                viewModel.recorderStatus = .success
            }
        }
                    
        Button("Cancel", role: .cancel) {
            viewModel.recorderStatus = .success
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderView()
            Divider()
            HStack{
                RecordingControlsView()
                AudioInspectorView()
                    .frame(maxWidth: 250.0)
            }
            Divider()
            
            let intoRecording = [RecordingState.paused, RecordingState.recording].contains(viewModel.recordingState)
            RecordingsListView()
                .disabled(intoRecording)
        }
        .alert(viewModel.recorderStatus.alertTitle, isPresented: .constant(viewModel.recorderStatus.showError)) {
            AlertBody
        } message: {
            Text(viewModel.recorderStatus.text)
        }
    }
}
