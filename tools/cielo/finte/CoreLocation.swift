@_exported import Foundation
public typealias CLLocationDegrees = Double
public typealias CLLocationAccuracy = Double
public typealias CLLocationDistance = Double
public struct CLLocationCoordinate2D: Sendable { public var latitude = 0.0, longitude = 0.0 }
public final class CLLocation: NSObject, @unchecked Sendable { public init(latitude: Double, longitude: Double) {}; public var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D() }; public var horizontalAccuracy: Double { 0 }; public var verticalAccuracy: Double { 0 }; public var altitude: Double { 0 } }
public enum CLAuthorizationStatus: Int32 { case notDetermined, restricted, denied, authorizedAlways, authorizedWhenInUse }
public protocol CLLocationManagerDelegate: AnyObject { func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]); func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) }
public class CLLocationManager: NSObject { public weak var delegate: (any CLLocationManagerDelegate)?; public var desiredAccuracy = 0.0, distanceFilter = 0.0; public var authorizationStatus: CLAuthorizationStatus { .denied }; public func requestWhenInUseAuthorization() {}; public func startUpdatingLocation() {}; public func stopUpdatingLocation() {}; public var location: CLLocation? { nil } }
public let kCLLocationAccuracyHundredMeters = 100.0
