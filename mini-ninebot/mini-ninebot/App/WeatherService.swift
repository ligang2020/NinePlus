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

    var title: String {
        if condition == .ice { return "冻雨 · 注意结冰" }
        if condition == .storm { return "雷暴 · 注意安全" }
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
        case 61, 63, 65, 80, 81, 82: return .rain
        case 51, 53, 55: return .drizzle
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

    init() {
        cache = UserDefaults.standard.data(forKey: cacheKey).flatMap { try? JSONDecoder().decode(Cache.self, from: $0) }
    }

    func refresh(for coordinate: CLLocationCoordinate2D?) async {
        let requestID = UUID()
        activeRequest = requestID
        guard let coordinate, CLLocationCoordinate2DIsValid(coordinate) else {
            isLoading = false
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
        weather = cacheAge < 3600 ? nearbyCache?.weather : nil
        if cacheAge < 600 {
            isLoading = false
            message = nil
            return
        }

        isLoading = true
        message = weather == nil ? nil : "正在更新 · 上次天气"
        defer { if activeRequest == requestID { isLoading = false } }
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
            request.setValue("NinePlus/60 (https://github.com/ligang2020/NinePlus)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let result = try JSONDecoder().decode(Forecast.self, from: data).current
            guard !Task.isCancelled, activeRequest == requestID else { return }
            let latest = NinebotWeather(
                temperature: result.temperature,
                feelsLike: result.feelsLike,
                windSpeed: result.windSpeed,
                code: result.code,
                observedAt: Date(timeIntervalSince1970: result.time),
                isDay: result.isDay == 1
            )
            let updated = Cache(latitude: latitude, longitude: longitude, weather: latest, fetchedAt: Date())
            weather = latest
            cache = updated
            message = nil
            if let encoded = try? JSONEncoder().encode(updated) { UserDefaults.standard.set(encoded, forKey: cacheKey) }
        } catch {
            guard !Task.isCancelled, activeRequest == requestID else { return }
            message = weather == nil ? "天气暂不可用" : "更新失败 · 上次天气"
        }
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
