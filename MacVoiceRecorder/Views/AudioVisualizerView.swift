//
//  AudioVisualizerView.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import SwiftUI

struct AudioVisualizerView: View {
    let level: Float
    let isRecording: Bool
    @State private var bars: [Float] = Array(repeating: 0, count: 50)
    
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<bars.count, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(
                        colors: [waveColorDown , waveColorMiddle, waveColorUp],
                        startPoint: .bottom,
                        endPoint: .top
                    ))
                    .frame(height: CGFloat(bars[index]) * 60)
                    .animation(.easeOut(duration: 0.1), value: bars[index])
            }
        }
        .onChange(of: level) { _, newLevel in
            updateBars(with: newLevel)
        }
        .onChange(of: isRecording) { _, isRecording in
            if !isRecording {
                bars = Array(repeating: 0, count: 50)
            }
        }
    }
    
    private func updateBars(with newLevel: Float) {
        bars.removeFirst()
        bars.append(isRecording ? newLevel : 0)
    }
}

#Preview {
    AudioVisualizerView(level: 2, isRecording: true)
        .frame(width: 300,height: 200)
}
