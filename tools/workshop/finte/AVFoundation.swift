@_exported import Foundation
public enum AVMediaType: Sendable { case video }
public enum AVAuthorizationStatus: Int { case notDetermined, restricted, denied, authorized }
public class AVCaptureDevice { public class func requestAccess(for mediaType: AVMediaType) async -> Bool { true }; public class func authorizationStatus(for mediaType: AVMediaType) -> AVAuthorizationStatus { .authorized } }
