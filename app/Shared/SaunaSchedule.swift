import Foundation

/// One scheduled sauna event: at a time, on chosen weekdays (or once on a date),
/// turn the sauna on (optionally setting target/light/timer) or off.
///
/// Shared between the iOS app (which edits them and syncs to saunad) and the
/// watchOS companion (which only displays them). The computed `*Summary` strings
/// give the watch a ready-made, phone-free rendering.
struct SaunaSchedule: Identifiable, Codable, Equatable {
    var id = UUID()
    var enabled = true
    var hour = 6
    var minute = 30
    /// Weekdays this repeats on, 1...7 (1 = Sunday, Calendar convention).
    /// Empty means a one-time schedule — see `onceDate`.
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]   // Mon–Fri
    /// For one-time schedules (weekdays empty): the day to fire on.
    var onceDate: Date? = nil
    /// true = turn on (apply the set fields); false = turn off.
    var turnOn = true
    /// When true, `hour:minute` is when the target should be *reached*; heating
    /// starts `preheatLeadMin` earlier. When false, it's when heating *starts*.
    var readyBy = false
    /// When true, the preheat lead is learned (HeatingModel); when false, uses the
    /// manual `preheatLeadMin`.
    var autoPreheat = true
    /// Minutes of preheat lead (manual, or the last auto estimate stored for display).
    var preheatLeadMin = 45
    /// Fields applied when turning on; nil means "leave as is".
    var targetTempF: Int? = 150
    var chromoColor: String? = "White"
    /// A scheduled session always has a duration — a "heat forever" schedule is a footgun
    /// (it only stops at the deadman). Kept Optional for decoding older stored schedules;
    /// the editor coerces nil to a real value, so saved schedules are never nil.
    var timerMin: Int? = 30

    var isOneTime: Bool { weekdays.isEmpty }

    private func string(h: Int, m: Int) -> String {
        var c = DateComponents(); c.hour = h; c.minute = m
        let date = Calendar.current.date(from: c) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    /// The anchor time — start time, or (when readyBy) the target-reached time.
    var timeString: String { string(h: hour, m: minute) }

    /// When readyBy, the time heating actually starts (anchor − lead).
    var startTimeString: String {
        let total = (hour * 60 + minute - preheatLeadMin + 1440) % 1440
        return string(h: total / 60, m: total % 60)
    }

    /// e.g. "Mon–Fri", "Every day", "Weekends", "Once · Nov 12".
    var repeatSummary: String {
        if isOneTime {
            guard let d = onceDate else { return "Once" }
            return "Once · " + d.formatted(.dateTime.month(.abbreviated).day())
        }
        if weekdays.count == 7 { return "Every day" }
        if weekdays == [1, 7] { return "Weekends" }
        if weekdays == [2, 3, 4, 5, 6] { return "Weekdays" }
        let symbols = Calendar.current.shortWeekdaySymbols      // ["Sun",...]
        return weekdays.sorted().map { symbols[$0 - 1] }.joined(separator: " ")
    }

    /// e.g. "On · 165° · Red", "Off".
    var actionSummary: String {
        guard turnOn else { return "Off" }
        var parts = ["On"]
        if let t = targetTempF { parts.append("\(t)°") }
        if let c = chromoColor, c != "Off" { parts.append(c) }
        if let m = timerMin { parts.append("\(m)m") }
        return parts.joined(separator: " · ")
    }
}
