import Foundation
public class AVAudioFormat { public var sampleRate = 0.0; public var channelCount: UInt32 = 1 }
public class AVAudioPCMBuffer { public var format = AVAudioFormat(); public var frameLength: UInt32 = 0; public var floatChannelData: UnsafePointer<UnsafeMutablePointer<Float>>? ; public var stride = 1 }
