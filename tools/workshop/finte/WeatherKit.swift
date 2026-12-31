@_exported import CoreLocation
public struct HourWeather: Sendable { public var date = Date(), cloudCover = 0.0 }
public struct Forecast<Element: Sendable>: Sendable { public var forecast: [Element] = [] }
public struct WeatherQuery<T: Sendable>: Sendable { public static var hourly: WeatherQuery<Forecast<HourWeather>> { WeatherQuery<Forecast<HourWeather>>() } }
public final class WeatherService: Sendable { public static let shared = WeatherService(); public func weather<T>(for location: CLLocation, including dataSet: WeatherQuery<T>) async throws -> T { fatalError() } }
