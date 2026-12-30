@_exported import SwiftUI
import ActivityKit
import AppIntents
@MainActor public protocol WidgetConfiguration {}
@MainActor public protocol Widget { associatedtype Body: WidgetConfiguration; var body: Body { get }; init() }
@resultBuilder public struct WidgetBundleBuilder { public static func buildBlock<each W: Widget>(_ w: repeat each W) {}; public static func buildBlock() {}; public static func buildOptional(_ v: Void?) {}; public static func buildExpression<W: Widget>(_ w: W) -> W { w }; public static func buildLimitedAvailability(_ v: Void) {} }
public struct ActivityViewContext<A: ActivityAttributes> { public let attributes: A, state: A.ContentState, isStale = false, activityID = "" }
public struct DynamicIslandExpandedRegionPosition: Sendable { public static let leading = DynamicIslandExpandedRegionPosition(), trailing = DynamicIslandExpandedRegionPosition(), center = DynamicIslandExpandedRegionPosition(), bottom = DynamicIslandExpandedRegionPosition() }
public struct DynamicIslandExpandedRegion<C: View> { public init(_ p: DynamicIslandExpandedRegionPosition, priority: Double = 0, @ViewBuilder content: () -> C) {} }
public struct DynamicIslandExpandedContent<C> {}
@resultBuilder public struct DynamicIslandExpandedContentBuilder { public static func buildBlock<A: View>(_ a: DynamicIslandExpandedRegion<A>) -> DynamicIslandExpandedContent<A> { .init() }; public static func buildBlock<A: View, B: View>(_ a: DynamicIslandExpandedRegion<A>, _ b: DynamicIslandExpandedRegion<B>) -> DynamicIslandExpandedContent<(A, B)> { .init() }; public static func buildBlock<A: View, B: View, C: View>(_ a: DynamicIslandExpandedRegion<A>, _ b: DynamicIslandExpandedRegion<B>, _ c: DynamicIslandExpandedRegion<C>) -> DynamicIslandExpandedContent<(A, B, C)> { .init() } }
@MainActor public struct DynamicIsland {
    public init<E, L: View, T: View, M: View>(@DynamicIslandExpandedContentBuilder expanded: @escaping () -> DynamicIslandExpandedContent<E>, @ViewBuilder compactLeading: @escaping () -> L, @ViewBuilder compactTrailing: @escaping () -> T, @ViewBuilder minimal: @escaping () -> M) {}
    public func widgetURL(_ u: URL?) -> DynamicIsland { self }; public func keylineTint(_ c: Color?) -> DynamicIsland { self }; public func contentMargins(_ e: Edge.Set = .all, _ l: CGFloat, for: DynamicIslandMode) -> DynamicIsland { self }
}
public struct DynamicIslandMode: Sendable { public static let expanded = DynamicIslandMode(), compactLeading = DynamicIslandMode(), compactTrailing = DynamicIslandMode(), minimal = DynamicIslandMode() }
public struct ActivityConfiguration<A: ActivityAttributes>: WidgetConfiguration { public init<C: View>(for: A.Type, @ViewBuilder content: @escaping (ActivityViewContext<A>) -> C, dynamicIsland: @escaping (ActivityViewContext<A>) -> DynamicIsland) {} }
extension View { nonisolated public func activityBackgroundTint(_ c: Color?) -> some View { self }; nonisolated public func activitySystemActionForegroundColor(_ c: Color?) -> some View { self }; nonisolated public func widgetURL(_ u: URL?) -> some View { self } }
extension Button { nonisolated public init<I: AppIntent>(intent: I, @ViewBuilder label: () -> L) { self.init(action: {}, label: label) } }
@MainActor public protocol ControlWidgetConfiguration {}
@MainActor public protocol ControlWidget: Widget { associatedtype Body = ConfigurazioneControllo }
public struct ConfigurazioneControllo: WidgetConfiguration, ControlWidgetConfiguration {}
@MainActor public protocol WidgetBundle { associatedtype Body; @WidgetBundleBuilder var body: Body { get }; init() }
