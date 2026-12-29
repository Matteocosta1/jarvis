@_exported import Foundation
public struct CMRotationMatrix { public var m11 = 0.0, m12 = 0.0, m13 = 0.0, m21 = 0.0, m22 = 0.0, m23 = 0.0, m31 = 0.0, m32 = 0.0, m33 = 0.0 }
public struct CMAcceleration { public var x = 0.0, y = 0.0, z = 0.0 }
public struct CMRotationRate { public var x = 0.0, y = 0.0, z = 0.0 }
public enum CMMagneticFieldCalibrationAccuracy: Int32 { case uncalibrated = -1, low, medium, high }
public struct CMCalibratedMagneticField { public var accuracy = CMMagneticFieldCalibrationAccuracy.low }
public class CMAttitude: NSObject { public var rotationMatrix: CMRotationMatrix { CMRotationMatrix() } }
public class CMLogItem: NSObject { public var timestamp: TimeInterval { 0 } }
public class CMDeviceMotion: CMLogItem { public var attitude: CMAttitude { CMAttitude() }; public var gravity: CMAcceleration { CMAcceleration() }; public var rotationRate: CMRotationRate { CMRotationRate() }; public var magneticField: CMCalibratedMagneticField { CMCalibratedMagneticField() } }
public struct CMAttitudeReferenceFrame: OptionSet { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let xMagneticNorthZVertical = CMAttitudeReferenceFrame(rawValue: 4), xTrueNorthZVertical = CMAttitudeReferenceFrame(rawValue: 8) }
public class CMMotionManager: NSObject { public class func availableAttitudeReferenceFrames() -> CMAttitudeReferenceFrame { [] }; public var isDeviceMotionAvailable: Bool { false }; public var isDeviceMotionActive: Bool { false }; public var deviceMotionUpdateInterval: TimeInterval = 0; public func startDeviceMotionUpdates(using r: CMAttitudeReferenceFrame) {}; public func stopDeviceMotionUpdates() {}; public var deviceMotion: CMDeviceMotion? { nil } }
