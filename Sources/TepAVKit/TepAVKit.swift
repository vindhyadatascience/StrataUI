import Foundation
import TepCore

#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(AVKit)
@_exported import AVKit
#else
public typealias AVPlayerItem = TepAVPlayerItem
public typealias AVPlayer = TepAVPlayer
public typealias VideoPlayer = TepVideoPlayer
public typealias AVAudioPlayer = TepAudioPlayer
public typealias AVAudioPlayerDelegate = TepAudioPlayerDelegate
#endif
