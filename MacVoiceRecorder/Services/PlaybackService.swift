//
//  PlaybackService.swift
//  MacVoiceRecorder
//
//  Created by admin on 22.11.2025.
//

import Foundation
import AVFoundation

protocol AudioPlaybackServiceProtocol {
    func play(url: URL) throws
    func stop()
    func isPlaying(url: URL) -> Bool
    var currentPlayingURL: URL? { get }
    var currentTime: TimeInterval { get }
    var duration: TimeInterval { get }
}

class AudioPlaybackService: NSObject, AudioPlaybackServiceProtocol, AVAudioPlayerDelegate {
    private var audioPlayer: AVAudioPlayer?
    var onPlaybackFinished: (() -> Void)?
    var onTimeUpdate: ((TimeInterval, TimeInterval) -> Void)?
    private var timer: Timer?
    
    var currentPlayingURL: URL? {
        audioPlayer?.url
    }
    
    var currentTime: TimeInterval {
        audioPlayer?.currentTime ?? 0
    }
    
    var duration: TimeInterval {
        audioPlayer?.duration ?? 0
    }
    
    func play(url: URL) throws {
        if (audioPlayer != nil) {
            stop()
        }
        
        audioPlayer = try AVAudioPlayer(contentsOf: url)
        audioPlayer?.delegate = self
        audioPlayer?.play()
        
        startTimer()
    }
    
    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        stopTimer()
    }
    
    func isPlaying(url: URL) -> Bool {
        guard let player = audioPlayer else { return false }
        return player.isPlaying && player.url == url
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self, let player = self.audioPlayer else { return }
            self.onTimeUpdate?(player.currentTime, player.duration)
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        stopTimer()
        audioPlayer = nil
        onPlaybackFinished?()
    }
}


