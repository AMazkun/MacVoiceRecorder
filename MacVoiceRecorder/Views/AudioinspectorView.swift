//
//  AudioinspectorView.swift
//  MacVoiceRecorder
//
//  Created by admin on 23.11.2025.
//

import SwiftUI

// MARK: - SwiftUI Preview

struct AudioInspectorView: View {
    @StateObject private var model = AudioInspectorModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Built-In Microphone Status").font(.headline)
            HStack { Text("ID:"); Spacer(); Text("\(model.deviceID)") }
            HStack { Text("Sample Rate:"); Spacer(); Text("\(model.sampleRate, specifier: "%.0f") Hz") }
            HStack { Text("Channels:"); Spacer(); Text("\(model.channels)") }
            VStack(alignment: .leading) {
                Text("Format:");
                HStack{
                    Spacer()
                    Text(model.formatID)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let err = model.lastError {
                Text("⚠️ Error: \(err)").foregroundColor(.red)
            }
        }
        .padding()
        .onAppear { model.startMonitoring() }
        .onDisappear { model.stopMonitoring() }
    }
}

struct AudioInspectorView_Previews: PreviewProvider {
    static var previews: some View {
        AudioInspectorView()
            .frame(maxWidth: 250)
    }
}
