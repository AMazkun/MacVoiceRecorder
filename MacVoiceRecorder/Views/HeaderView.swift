//
//  HeaderView.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import SwiftUI

struct HeaderView: View {
    var body: some View {
        HStack {
            Text("Audio Recorder")
                .font(.title)
                .fontWeight(.bold)
            Spacer()
        }
        .padding()
        .background(Color(NSColor.windowBackgroundColor))
    }
}

#Preview {
    HeaderView()
}
