import Foundation
public struct LocalizedStringResource: ExpressibleByStringInterpolation, Sendable { public init(stringLiteral: String) {} }
public protocol CustomLocalizedStringResourceConvertible { var localizedStringResource: LocalizedStringResource { get } }
public struct IntentDescription: ExpressibleByStringLiteral, Sendable { public init(stringLiteral: String) {}; public init(_ s: LocalizedStringResource) {} }
public protocol IntentResult: Sendable {}
public struct Esito: IntentResult {}
extension IntentResult where Self == Esito { public static func result() -> Esito { Esito() } }
public protocol AppIntent: Sendable { associatedtype R: IntentResult; static var title: LocalizedStringResource { get }; func perform() async throws -> R; init() }
public protocol LiveActivityIntent: AppIntent {}
public protocol AudioRecordingIntent: AppIntent {}
@propertyWrapper public struct IntentParameter<V>: Sendable { public var wrappedValue: V { get { fatalError() } nonmutating set {} }; public init(title: LocalizedStringResource) {} }
extension AppIntent { public typealias Parameter = IntentParameter }
