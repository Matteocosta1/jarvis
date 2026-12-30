import Foundation
public enum UNAuthorizationStatus: Int, Sendable { case notDetermined, denied, authorized }
public final class UNNotificationSettings: @unchecked Sendable { public var authorizationStatus: UNAuthorizationStatus { .authorized } }
public class UNNotificationSound: @unchecked Sendable { public static let `default` = UNNotificationSound() }
open class UNNotificationContent: @unchecked Sendable { public init() {} }
public class UNMutableNotificationContent: UNNotificationContent, @unchecked Sendable { public override init() { super.init() }; public var title = "", body = "", sound: UNNotificationSound?, userInfo: [AnyHashable: Any] = [:] }
open class UNNotificationTrigger: @unchecked Sendable { public init() {} }
public class UNTimeIntervalNotificationTrigger: UNNotificationTrigger, @unchecked Sendable { public init(timeInterval: Double, repeats: Bool) { super.init() } }
public class UNNotificationRequest: @unchecked Sendable { public init(identifier: String, content: UNNotificationContent, trigger: UNNotificationTrigger?) {} }
public final class UNUserNotificationCenter: @unchecked Sendable { public class func current() -> UNUserNotificationCenter { UNUserNotificationCenter() }; public func notificationSettings() async -> UNNotificationSettings { UNNotificationSettings() }; public func add(_ r: UNNotificationRequest) async throws {} }
