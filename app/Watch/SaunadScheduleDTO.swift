import Foundation

/// Decodes saunad's `/schedules` wire format (the shape the phone POSTs) into the
/// shared `SaunaSchedule`, so the watch can pull schedules straight from the bridge
/// over home WiFi with no phone involved.
struct SaunadSchedulesResponse: Decodable {
    let schedules: [SaunadScheduleDTO]
}

struct SaunadScheduleDTO: Decodable {
    let id: String
    let enabled: Bool
    let hour: Int
    let minute: Int
    let weekdays: [Int]
    let onceDate: Double?      // epoch seconds, or null
    let turnOn: Bool
    let readyBy: Bool
    let autoPreheat: Bool
    let preheatLeadMin: Int
    let targetTempF: Int?
    let chromoColor: String?
    let timerMin: Int?

    func toSchedule() -> SaunaSchedule {
        var s = SaunaSchedule()
        if let uuid = UUID(uuidString: id) { s.id = uuid }
        s.enabled = enabled
        s.hour = hour
        s.minute = minute
        s.weekdays = Set(weekdays)
        s.onceDate = onceDate.map { Date(timeIntervalSince1970: $0) }
        s.turnOn = turnOn
        s.readyBy = readyBy
        s.autoPreheat = autoPreheat
        s.preheatLeadMin = preheatLeadMin
        s.targetTempF = targetTempF
        s.chromoColor = chromoColor
        s.timerMin = timerMin
        return s
    }
}
