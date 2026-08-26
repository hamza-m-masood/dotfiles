// orgcal — export macOS Calendar (EventKit) events to an org-mode file.
//
// Reads whatever calendars Calendar.app has configured, including the Exchange
// account, and writes a flat list of headings with org timestamps so the file
// can be dropped into `org-agenda-files'. Read-only: nothing is ever written
// back to the calendar.
//
// Build:  swiftc -O -o ~/.local/bin/orgcal orgcal.swift
// Usage:  orgcal [--days-back N] [--days-ahead N] [--out PATH]

import EventKit
import Foundation

// ---------------------------------------------------------------- arguments

var daysBack = 7
var daysAhead = 60
var outPath = ("~/org/calendar.org" as NSString).expandingTildeInPath

var args = Array(CommandLine.arguments.dropFirst())
while let flag = args.first {
    args.removeFirst()
    func value(_ name: String) -> String {
        guard let v = args.first else {
            FileHandle.standardError.write("orgcal: \(name) needs a value\n".data(using: .utf8)!)
            exit(2)
        }
        args.removeFirst()
        return v
    }
    switch flag {
    case "--days-back":  daysBack = Int(value(flag)) ?? daysBack
    case "--days-ahead": daysAhead = Int(value(flag)) ?? daysAhead
    case "--out":        outPath = (value(flag) as NSString).expandingTildeInPath
    default:
        FileHandle.standardError.write("orgcal: unknown flag \(flag)\n".data(using: .utf8)!)
        exit(2)
    }
}

// --------------------------------------------------------------- permission

let store = EKEventStore()
let sem = DispatchSemaphore(value: 0)
var granted = false
var authError: Error?

if #available(macOS 14.0, *) {
    store.requestFullAccessToEvents { ok, err in
        granted = ok; authError = err; sem.signal()
    }
} else {
    store.requestAccess(to: .event) { ok, err in
        granted = ok; authError = err; sem.signal()
    }
}
sem.wait()

guard granted else {
    let detail = authError.map { ": \($0.localizedDescription)" } ?? ""
    FileHandle.standardError.write("""
    orgcal: calendar access denied\(detail)
    Grant access in System Settings > Privacy & Security > Calendars,
    for the terminal application this was run from.

    """.data(using: .utf8)!)
    exit(1)
}

// ------------------------------------------------------------------- fetch

let cal = Calendar.current
let now = Date()
let start = cal.date(byAdding: .day, value: -daysBack, to: cal.startOfDay(for: now))!
let end = cal.date(byAdding: .day, value: daysAhead, to: cal.startOfDay(for: now))!

let calendars = store.calendars(for: .event)
let predicate = store.predicateForEvents(withStart: start, end: end, calendars: calendars)
let events = store.events(matching: predicate).sorted {
    ($0.startDate ?? .distantPast) < ($1.startDate ?? .distantPast)
}

// ------------------------------------------------------------- formatting

let dayFmt = DateFormatter()
dayFmt.locale = Locale(identifier: "en_US_POSIX")
dayFmt.dateFormat = "yyyy-MM-dd EEE"

let timeFmt = DateFormatter()
timeFmt.locale = Locale(identifier: "en_US_POSIX")
timeFmt.dateFormat = "HH:mm"

let stampFmt = DateFormatter()
stampFmt.locale = Locale(identifier: "en_US_POSIX")
stampFmt.dateFormat = "yyyy-MM-dd EEE HH:mm"

/// Build an inactive-safe active org timestamp for an event.
func orgTimestamp(_ event: EKEvent) -> String {
    guard let s = event.startDate else { return "" }
    let e = event.endDate ?? s

    if event.isAllDay {
        // EventKit reports all-day end as the final day (often 23:59:59 local).
        let sDay = cal.startOfDay(for: s)
        let eDay = cal.startOfDay(for: e)
        if sDay == eDay { return "<\(dayFmt.string(from: s))>" }
        return "<\(dayFmt.string(from: s))>--<\(dayFmt.string(from: e))>"
    }

    if cal.isDate(s, inSameDayAs: e) {
        return "<\(dayFmt.string(from: s)) \(timeFmt.string(from: s))-\(timeFmt.string(from: e))>"
    }
    return "<\(stampFmt.string(from: s))>--<\(stampFmt.string(from: e))>"
}

/// Collapse to a single line and neutralise characters that break a heading.
func headline(_ raw: String?) -> String {
    var t = (raw ?? "(no title)")
        .replacingOccurrences(of: "\n", with: " ")
        .replacingOccurrences(of: "\r", with: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { t = "(no title)" }
    // A leading '*' would be parsed as a deeper heading level.
    while t.hasPrefix("*") { t.removeFirst() }
    return t.trimmingCharacters(in: .whitespaces)
}

/// Property values must not contain newlines.
func propValue(_ raw: String?) -> String? {
    guard let raw else { return nil }
    let v = raw
        .replacingOccurrences(of: "\n", with: " ")
        .replacingOccurrences(of: "\r", with: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
    return v.isEmpty ? nil : v
}

let meetingLink = try! NSRegularExpression(
    pattern: #"https://[^\s>"']*(teams\.microsoft\.com|teams\.live\.com|zoom\.us|meet\.google\.com|whereby\.com|webex\.com)[^\s>"']*"#,
    options: [.caseInsensitive])

/// Pull a video-conference URL out of the invite text, so the whole Teams
/// boilerplate does not have to be carried into the org file.
func conferenceURL(_ event: EKEvent) -> String? {
    let haystack = [event.location, event.notes, event.url?.absoluteString]
        .compactMap { $0 }.joined(separator: "\n")
    let range = NSRange(haystack.startIndex..<haystack.endIndex, in: haystack)
    guard let m = meetingLink.firstMatch(in: haystack, range: range),
          let r = Range(m.range, in: haystack) else { return nil }
    return String(haystack[r])
}

/// Skip events this account has declined, and cancelled ones.
func isDeclined(_ event: EKEvent) -> Bool {
    if event.status == .canceled { return true }
    guard let attendees = event.attendees else { return false }
    return attendees.contains { $0.isCurrentUser && $0.participantStatus == .declined }
}

// ------------------------------------------------------------------ output

var out = """
#+TITLE: Calendar
#+CATEGORY: cal
# GENERATED FILE — do not edit. Rewritten by `orgcal'; edits will be lost.
# Source: macOS Calendar (EventKit). Window: -\(daysBack)d .. +\(daysAhead)d.


"""

var written = 0
for event in events where !isDeclined(event) {
    out += "* \(headline(event.title))\n"
    out += "  \(orgTimestamp(event))\n"

    var props: [(String, String)] = []
    if let v = propValue(event.calendar?.title)         { props.append(("CALENDAR", v)) }
    if let v = propValue(event.location)                { props.append(("LOCATION", v)) }
    if let v = propValue(event.organizer?.name)         { props.append(("ORGANIZER", v)) }
    if let v = conferenceURL(event)                     { props.append(("MEETING_URL", v)) }
    if event.hasAttendees, let n = event.attendees?.count { props.append(("ATTENDEES", "\(n)")) }

    if !props.isEmpty {
        out += "  :PROPERTIES:\n"
        for (k, v) in props { out += "  :\(k): \(v)\n" }
        out += "  :END:\n"
    }
    written += 1
}

let tmp = outPath + ".tmp"
do {
    try out.write(toFile: tmp, atomically: true, encoding: .utf8)
    // Atomic swap so org never reads a half-written file.
    _ = try FileManager.default.replaceItemAt(URL(fileURLWithPath: outPath),
                                              withItemAt: URL(fileURLWithPath: tmp))
} catch {
    // replaceItemAt fails when the destination does not exist yet.
    do {
        try out.write(toFile: outPath, atomically: true, encoding: .utf8)
        try? FileManager.default.removeItem(atPath: tmp)
    } catch {
        FileHandle.standardError.write("orgcal: cannot write \(outPath): \(error)\n".data(using: .utf8)!)
        exit(1)
    }
}

FileHandle.standardError.write("orgcal: wrote \(written) events to \(outPath)\n".data(using: .utf8)!)
