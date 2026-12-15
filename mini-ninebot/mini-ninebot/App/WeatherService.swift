import Combine
import CoreLocation
import Foundation

struct NinebotWeather: Codable, Equatable {
    var temperature: Double
    var feelsLike: Double
    var windSpeed: Double
    var code: Int
    var observedAt: Date
    var isDay: Bool
    var uvIndex: Double? = nil
    var usAQI: Int? = nil

    var title: String {
        if condition == .ice { return "冻雨 · 注意结冰" }
        if code >= 95 { return "雷暴 · 注意安全" }
        if condition == .blizzard { return windSpeed >= 40 ? "大雪 · 强风" : "大雪" }
        return condition.title
    }
    var condition: TeslaWeather {
        switch code {
        case 0: return .clear
        case 1, 2, 3, 45, 48: return .cloudy
        case 56, 57, 66, 67: return .ice
        case 71, 73, 77: return .snow
        case 75, 85, 86: return .blizzard
        case 95, 96, 99: return .storm
        case 65, 82: return .storm
        case 51, 53, 55, 61, 63, 80, 81: return .rain
        default: return .cloudy
        }
    }

    var isHazardous: Bool { [.ice, .blizzard, .storm].contains(condition) }
}

@MainActor
final class NinebotWeatherModel: ObservableObject {
    @Published private(set) var weather: NinebotWeather?
    @Published private(set) var isLoading = false
    @Published private(set) var message: String?

    private struct Cache: Codable {
        var latitude: Double
        var longitude: Double
        var weather: NinebotWeather
        var fetchedAt: Date
    }
    private let cacheKey = "NinePlus.liveWeather.v2"
    private var cache: Cache?
    private var activeRequest: UUID?
    private var displayedLocation: CLLocation?

    func weather(for snapshot: NinebotVehicleSnapshot?) -> NinebotWeather? {
        guard let latitude = snapshot?.state.latitude, let longitude = snapshot?.state.longitude,
              latitude != 0 || longitude != 0, let displayedLocation,
              displayedLocation.distance(from: CLLocation(latitude: latitude, longitude: longitude)) < 3_000 else { return nil }
        return weather
    }

    init() {
        cache = UserDefaults.standard.data(forKey: cacheKey).flatMap { try? JSONDecoder().decode(Cache.self, from: $0) }
    }

    func refresh(for coordinate: CLLocationCoordinate2D?) async {
        let requestID = UUID()
        activeRequest = requestID
        guard let coordinate, CLLocationCoordinate2DIsValid(coordinate) else {
            isLoading = false
            displayedLocation = nil
            weather = nil
            message = "同步车辆位置后获取实时天气"
            return
        }

        let latitude = (coordinate.latitude * 100).rounded() / 100
        let longitude = (coordinate.longitude * 100).rounded() / 100
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let nearbyCache = cache.flatMap { item -> Cache? in
            let cachedLocation = CLLocation(latitude: item.latitude, longitude: item.longitude)
            return location.distance(from: cachedLocation) < 3_000 ? item : nil
        }
        let cacheAge = nearbyCache.map { Date().timeIntervalSince($0.fetchedAt) } ?? .infinity
        displayedLocation = nearbyCache.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
        weather = cacheAge < 3600 ? nearbyCache?.weather : nil
        if cacheAge < 600, let weather, weather.uvIndex != nil, weather.usAQI != nil {
            isLoading = false
            message = nil
            return
        }

        isLoading = true
        message = weather == nil ? nil : "正在更新 · 上次天气"
        defer { if activeRequest == requestID { isLoading = false } }
        async let air = Self.airQuality(latitude: latitude, longitude: longitude)
        do {
            var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
            components.queryItems = [
                URLQueryItem(name: "latitude", value: String(latitude)),
                URLQueryItem(name: "longitude", value: String(longitude)),
                URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,is_day,weather_code,wind_speed_10m"),
                URLQueryItem(name: "timeformat", value: "unixtime"),
            ]
            var request = URLRequest(url: components.url!)
            request.timeoutInterval = 12
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
            request.setValue("NinePlus/\(version) (https://github.com/ligang2020/NinePlus)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let result = try JSONDecoder().decode(Forecast.self, from: data).current
            guard !Task.isCancelled, activeRequest == requestID else { return }
            var latest = NinebotWeather(
                temperature: result.temperature,
                feelsLike: result.feelsLike,
                windSpeed: result.windSpeed,
                code: result.code,
                observedAt: Date(timeIntervalSince1970: result.time),
                isDay: result.isDay == 1
            )
            // Let the basic forecast drive the garage even when CAMS is slow or unavailable.
            if cacheAge < 3600 {
                latest.uvIndex = nearbyCache?.weather.uvIndex
                latest.usAQI = nearbyCache?.weather.usAQI
            }
            publish(latest, at: location)
            if let air = await air, !Task.isCancelled, activeRequest == requestID {
                latest.uvIndex = air.uvIndex
                latest.usAQI = air.usAQI
                publish(latest, at: location)
            } else {
                guard !Task.isCancelled, activeRequest == requestID else { return }
                latest.uvIndex = nil
                latest.usAQI = nil
                publish(latest, at: location)
            }
        } catch {
            guard !Task.isCancelled, activeRequest == requestID else { return }
            message = weather == nil ? "天气暂不可用" : "更新失败 · 上次天气"
        }
    }

    private func publish(_ latest: NinebotWeather, at location: CLLocation) {
        let coordinate = location.coordinate
        let updated = Cache(latitude: coordinate.latitude, longitude: coordinate.longitude, weather: latest, fetchedAt: Date())
        displayedLocation = location
        weather = latest
        cache = updated
        message = nil
        if let encoded = try? JSONEncoder().encode(updated) {
            UserDefaults.standard.set(encoded, forKey: cacheKey)
        }
    }

    private struct AirQuality: Decodable, Sendable {
        struct Current: Decodable, Sendable {
            var uvIndex: Double?
            var usAQI: Int?
            enum CodingKeys: String, CodingKey {
                case uvIndex = "uv_index"
                case usAQI = "us_aqi"
            }
        }
        var current: Current
    }

    private nonisolated static func airQuality(latitude: Double, longitude: Double) async -> AirQuality.Current? {
        var components = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "current", value: "uv_index,us_aqi"),
        ]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return (try? JSONDecoder().decode(AirQuality.self, from: data))?.current
    }

    private struct Forecast: Decodable {
        struct Current: Decodable {
            let time: Double
            let temperature_2m: Double
            let apparent_temperature: Double
            let weather_code: Int
            let is_day: Int
            let wind_speed_10m: Double
            var temperature: Double { temperature_2m }
            var feelsLike: Double { apparent_temperature }
            var code: Int { weather_code }
            var windSpeed: Double { wind_speed_10m }
            var isDay: Int { is_day }
        }
        let current: Current
    }
}
