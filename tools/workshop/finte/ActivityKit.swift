import Foundation
public protocol ActivityAttributes: Codable, Hashable, Sendable { associatedtype ContentState: Codable, Hashable, Sendable }
public struct ActivityContent<S: Codable & Hashable & Sendable>: Sendable { public var state: S; public var staleDate: Date?; public var relevanceScore: Double; public init(state: S, staleDate: Date?, relevanceScore: Double = 0) { self.state = state; self.staleDate = staleDate; self.relevanceScore = relevanceScore } }
public struct ActivityAuthorizationInfo: Sendable { public init() {}; public var areActivitiesEnabled: Bool { true }; public var frequentPushesEnabled: Bool { true } }
public enum ActivityState: Sendable { case active, ended, dismissed, stale }
public struct PushType: Sendable { public static let token = PushType(); public static func channel(_ s: String) -> PushType { .init() } }
public struct ActivityUIDismissalPolicy: Sendable { public static let `default` = ActivityUIDismissalPolicy(), immediate = ActivityUIDismissalPolicy(); public static func after(_ d: Date) -> ActivityUIDismissalPolicy { .init() } }
public final class Activity<A: ActivityAttributes>: Identifiable, @unchecked Sendable {
    public let id = "", attributes: A
    init(_ a: A) { attributes = a }
    public var content: ActivityContent<A.ContentState> { fatalError() }
    public var activityState: ActivityState { .active }
    public var pushToken: Data? { nil }
    public static var activities: [Activity<A>] { [] }
    public struct PushTokenUpdates: AsyncSequence, Sendable { public typealias Element = Data; public struct Iterator: AsyncIteratorProtocol { public mutating func next() async -> Data? { nil } }; public func makeAsyncIterator() -> Iterator { Iterator() } }
    public var pushTokenUpdates: PushTokenUpdates { PushTokenUpdates() }
    public static var pushToStartTokenUpdates: PushTokenUpdates { PushTokenUpdates() }
    public static var activityUpdates: AttivitaNuove { AttivitaNuove() }
    public struct AttivitaNuove: AsyncSequence, Sendable { public typealias Element = Activity<A>; public struct Iterator: AsyncIteratorProtocol { public mutating func next() async -> Activity<A>? { nil } }; public func makeAsyncIterator() -> Iterator { Iterator() } }
    public static func request(attributes: A, content: ActivityContent<A.ContentState>, pushType: PushType? = nil) throws -> Activity<A> { fatalError() }
    public func update(_ c: ActivityContent<A.ContentState>) async {}
    public func end(_ c: ActivityContent<A.ContentState>?, dismissalPolicy: ActivityUIDismissalPolicy = .default) async {}
}
