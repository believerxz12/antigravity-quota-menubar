import AppKit
import Foundation

// MARK: - Data Models

struct AgyUsageRoot: Decodable {
    let status: String?
    let command: AgyUsageCommand?
}

struct AgyUsageCommand: Decodable {
    let name: String?
    let data: AgyUsageData?
}

struct AgyUsageData: Decodable {
    let description: String?
    let groups: [AgyQuotaGroup]?
}

struct AgyQuotaGroup: Decodable {
    let name: String
    let description: String?
    let buckets: [AgyQuotaBucket]
}

struct AgyQuotaBucket: Decodable {
    let id: String?
    let name: String?
    let description: String?
    let window: String?
    let remaining_fraction: Double?
    let reset_time: String?
}

enum DisplayStyle: String {
    case compact = "compact"     // [ring] stacked 2-line: 5h 94% / 7d 97% (notch-friendly)
    case dual = "dual"           // [ring] stacked 2-line: G 94/97% / C 100/100% (notch-friendly)
    case wide = "wide"           // [ring] single-line: 5h 93.6% · 7d 96.6% (for wide displays)
    case minimal = "minimal"     // [ring] 94%
    case iconOnly = "icon_only"  // [double ring]
}

// MARK: - Formatting & Color Helpers

func quotaColor(for percent: Double) -> NSColor {
    if percent <= 0.0 {
        return NSColor.systemGray
    } else if percent <= 20.0 {
        return NSColor.systemRed
    } else if percent <= 50.0 {
        return NSColor.systemOrange
    } else {
        return NSColor.systemGreen
    }
}

func formatPercent(_ percent: Double) -> String {
    let clamped = max(0.0, min(100.0, percent))
    let rounded = (clamped * 10).rounded() / 10
    if rounded == rounded.rounded() {
        return String(format: "%.0f%%", rounded)
    }
    return String(format: "%.1f%%", rounded)
}

func parseISO8601(_ str: String?) -> Date? {
    guard let s = str, !s.isEmpty else { return nil }
    let fmtFrac = ISO8601DateFormatter()
    fmtFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = fmtFrac.date(from: s) { return d }
    let fmt = ISO8601DateFormatter()
    fmt.formatOptions = [.withInternetDateTime]
    return fmt.date(from: s)
}

func formatResetCountdown(_ iso: String?) -> String {
    guard let target = parseISO8601(iso) else {
        return "满额 · 暂未计时"
    }
    let diff = Int(target.timeIntervalSinceNow)
    if diff <= 0 {
        return "即将重置…"
    }

    let days = diff / 86400
    let hours = (diff % 86400) / 3600
    let mins = (diff % 3600) / 60

    let rel: String
    if days > 0 {
        rel = "\(days)天 \(hours)小时"
    } else if hours > 0 {
        rel = "\(hours)小时 \(mins)分"
    } else {
        rel = "\(max(1, mins))分钟"
    }

    let cal = Calendar.current
    let timeFmt = DateFormatter()
    timeFmt.dateFormat = "HH:mm"
    let hhmm = timeFmt.string(from: target)

    if cal.isDateInToday(target) {
        return "\(rel)后重置 · 今天 \(hhmm)"
    } else {
        let mdFmt = DateFormatter()
        mdFmt.dateFormat = "M/d HH:mm"
        return "\(rel)后重置 · \(mdFmt.string(from: target))"
    }
}

func drawDoubleRing(
    in rect: NSRect,
    outerFraction: Double,
    outerColor: NSColor,
    innerFraction: Double?,
    innerColor: NSColor?
) {
    let center = NSPoint(x: rect.midX, y: rect.midY)

    // Outer ring (5h limit)
    let outerWidth: CGFloat = 2.0
    let outerRadius = (min(rect.width, rect.height) / 2) - (outerWidth / 2) - 0.5

    let outerTrack = NSBezierPath()
    outerTrack.appendArc(withCenter: center, radius: outerRadius, startAngle: 0, endAngle: 360, clockwise: false)
    outerTrack.lineWidth = outerWidth
    NSColor.labelColor.withAlphaComponent(0.22).setStroke()
    outerTrack.stroke()

    let clampedOuter = max(0.0, min(1.0, outerFraction))
    if clampedOuter > 0.005 {
        let arc = NSBezierPath()
        arc.appendArc(
            withCenter: center,
            radius: outerRadius,
            startAngle: 90,
            endAngle: 90 - CGFloat(clampedOuter * 360.0),
            clockwise: true
        )
        arc.lineWidth = outerWidth
        arc.lineCapStyle = .round
        outerColor.setStroke()
        arc.stroke()
    }

    // Inner ring (weekly limit)
    if let innerFrac = innerFraction, let inColor = innerColor {
        let innerWidth: CGFloat = 1.8
        let innerRadius = outerRadius - 2.9
        if innerRadius > 1.5 {
            let innerTrack = NSBezierPath()
            innerTrack.appendArc(withCenter: center, radius: innerRadius, startAngle: 0, endAngle: 360, clockwise: false)
            innerTrack.lineWidth = innerWidth
            NSColor.labelColor.withAlphaComponent(0.18).setStroke()
            innerTrack.stroke()

            let clampedInner = max(0.0, min(1.0, innerFrac))
            if clampedInner > 0.005 {
                let innerArc = NSBezierPath()
                innerArc.appendArc(
                    withCenter: center,
                    radius: innerRadius,
                    startAngle: 90,
                    endAngle: 90 - CGFloat(clampedInner * 360.0),
                    clockwise: true
                )
                innerArc.lineWidth = innerWidth
                innerArc.lineCapStyle = .round
                inColor.setStroke()
                innerArc.stroke()
            }
        }
    }
}

func drawDoubleProgressRingImage(
    outerFraction: Double,
    outerColor: NSColor,
    innerFraction: Double?,
    innerColor: NSColor?,
    size: CGFloat = 16
) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
        drawDoubleRing(
            in: rect,
            outerFraction: outerFraction,
            outerColor: outerColor,
            innerFraction: innerFraction,
            innerColor: innerColor
        )
        return true
    }
    img.isTemplate = false
    return img
}

func drawStackedStatusImage(
    outerFraction: Double,
    outerColor: NSColor,
    innerFraction: Double?,
    innerColor: NSColor?,
    topText: String,
    bottomText: String
) -> NSImage {
    let height: CGFloat = 22
    let ringSize: CGFloat = 15
    let ringX: CGFloat = 1
    let textX: CGFloat = ringX + ringSize + 4

    let topFont = NSFont.monospacedDigitSystemFont(ofSize: 9.0, weight: .semibold)
    let bottomFont = NSFont.monospacedDigitSystemFont(ofSize: 9.0, weight: .medium)

    let measureTop = NSAttributedString(string: topText, attributes: [.font: topFont]).size()
    let measureBottom = NSAttributedString(string: bottomText, attributes: [.font: bottomFont]).size()
    let textWidth = ceil(max(measureTop.width, measureBottom.width))
    let totalWidth = textX + textWidth + 2

    let img = NSImage(size: NSSize(width: totalWidth, height: height), flipped: false) { _ in
        let ringRect = NSRect(x: ringX, y: (height - ringSize) / 2, width: ringSize, height: ringSize)
        drawDoubleRing(
            in: ringRect,
            outerFraction: outerFraction,
            outerColor: outerColor,
            innerFraction: innerFraction,
            innerColor: innerColor
        )

        let topAttr = NSAttributedString(string: topText, attributes: [
            .font: topFont,
            .foregroundColor: NSColor.labelColor,
        ])
        let bottomAttr = NSAttributedString(string: bottomText, attributes: [
            .font: bottomFont,
            .foregroundColor: NSColor.secondaryLabelColor,
        ])

        topAttr.draw(at: NSPoint(x: textX, y: 11.0))
        bottomAttr.draw(at: NSPoint(x: textX, y: 0.5))
        return true
    }
    img.isTemplate = false
    return img
}

// MARK: - Custom Native Menu Views

final class QuotaCardMenuView: NSView {
    init(group: AgyQuotaGroup, width: CGFloat = 308) {
        let sortedBuckets = group.buckets.sorted { a, b in
            let order: [String: Int] = ["5h": 0, "weekly": 1]
            return (order[a.window ?? ""] ?? 99) < (order[b.window ?? ""] ?? 99)
        }
        let headerHeight: CGFloat = 24
        let bucketHeight: CGFloat = 46
        let verticalPadding: CGFloat = 14
        let totalHeight = verticalPadding + headerHeight + CGFloat(sortedBuckets.count) * bucketHeight
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: totalHeight))

        let container = NSView(frame: NSRect(x: 12, y: 4, width: width - 24, height: totalHeight - 8))
        container.wantsLayer = true
        container.layer?.cornerRadius = 9
        container.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.045).cgColor
        addSubview(container)

        var yCursor = container.bounds.height - 24

        // Group title
        let titleLabel = NSTextField(labelWithString: group.name)
        titleLabel.font = NSFont.systemFont(ofSize: 12.5, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.frame = NSRect(x: 10, y: yCursor, width: container.bounds.width - 20, height: 18)
        container.addSubview(titleLabel)

        yCursor -= 6

        for bucket in sortedBuckets {
            yCursor -= bucketHeight
            let pct = (bucket.remaining_fraction ?? 0.0) * 100.0
            let color = quotaColor(for: pct)

            let winText: String
            switch bucket.window {
            case "5h": winText = "5 小时限额"
            case "weekly": winText = "每周限额"
            default: winText = bucket.name ?? "配额"
            }

            let rowName = NSTextField(labelWithString: winText)
            rowName.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
            rowName.textColor = .labelColor
            rowName.frame = NSRect(x: 10, y: yCursor + 28, width: 140, height: 15)
            container.addSubview(rowName)

            let pctLabel = NSTextField(labelWithString: formatPercent(pct))
            pctLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            pctLabel.textColor = color
            pctLabel.alignment = .right
            pctLabel.frame = NSRect(x: container.bounds.width - 78, y: yCursor + 27, width: 68, height: 16)
            container.addSubview(pctLabel)

            // Progress bar track
            let barWidth = container.bounds.width - 20
            let track = NSView(frame: NSRect(x: 10, y: yCursor + 18, width: barWidth, height: 5.5))
            track.wantsLayer = true
            track.layer?.cornerRadius = 2.75
            track.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.12).cgColor
            container.addSubview(track)

            let fillWidth = max(0, min(barWidth, barWidth * CGFloat((bucket.remaining_fraction ?? 0.0))))
            if fillWidth > 0 {
                let fill = NSView(frame: NSRect(x: 0, y: 0, width: fillWidth, height: 5.5))
                fill.wantsLayer = true
                fill.layer?.cornerRadius = 2.75
                fill.layer?.backgroundColor = color.cgColor
                track.addSubview(fill)
            }

            // Reset countdown
            let resetLabel = NSTextField(labelWithString: formatResetCountdown(bucket.reset_time))
            resetLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            resetLabel.textColor = .secondaryLabelColor
            resetLabel.frame = NSRect(x: 10, y: yCursor + 2, width: barWidth, height: 13)
            container.addSubview(resetLabel)
        }
    }

    required init?(coder: NSCoder) { fatalError() }
}

final class HeaderStatusMenuView: NSView {
    init(subtitle: String, width: CGFloat = 308) {
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 38))
        let title = NSTextField(labelWithString: "Antigravity 实时额度")
        title.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        title.textColor = .labelColor
        title.frame = NSRect(x: 14, y: 18, width: width - 28, height: 17)
        addSubview(title)

        let sub = NSTextField(labelWithString: subtitle)
        sub.font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        sub.textColor = .secondaryLabelColor
        sub.frame = NSRect(x: 14, y: 3, width: width - 28, height: 14)
        addSubview(sub)
    }

    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - App Delegate

final class QuotaBarAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var pollTimer: Timer?
    private var debounceWorkItem: DispatchWorkItem?

    private var groups: [AgyQuotaGroup] = []
    private var lastUpdated: Date?
    private var lastError: String?
    private var isFetching: Bool = false

    private let defaults = UserDefaults.standard
    private let kIntervalKey = "refreshIntervalSec"
    private let kStyleKey = "displayStyle"
    private let launchAgentLabel = "com.local.antigravity-quota-bar"

    private var refreshIntervalSec: Int {
        get {
            if defaults.object(forKey: kIntervalKey) == nil { return 60 }
            return defaults.integer(forKey: kIntervalKey)
        }
        set {
            defaults.set(newValue, forKey: kIntervalKey)
            restartPollTimerIfActive()
            rebuildMenu()
        }
    }

    private var displayStyle: DisplayStyle {
        get {
            DisplayStyle(rawValue: defaults.string(forKey: kStyleKey) ?? "") ?? .compact
        }
        set {
            defaults.set(newValue.rawValue, forKey: kStyleKey)
            updateStatusButton()
            rebuildMenu()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure single instance
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? launchAgentLabel)
        for app in running where app.processIdentifier != currentPID {
            app.terminate()
        }

        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            self,
            selector: #selector(handleWorkspaceAppChange(_:)),
            name: NSWorkspace.didLaunchApplicationNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleWorkspaceAppChange(_:)),
            name: NSWorkspace.didTerminateApplicationNotification,
            object: nil
        )
        wsCenter.addObserver(
            self,
            selector: #selector(handleSystemWake(_:)),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenChange(_:)),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        syncVisibilityWithAntigravity(immediateFetch: true)
    }

    // MARK: - Antigravity Process Presence Tracking

    private func isAntigravityRunning() -> Bool {
        for app in NSWorkspace.shared.runningApplications {
            if app.isTerminated { continue }
            if let bid = app.bundleIdentifier?.lowercased(), bid == "com.google.antigravity" {
                return true
            }
            if let url = app.bundleURL, url.lastPathComponent == "Antigravity.app" {
                return true
            }
        }
        return false
    }

    @objc private func handleWorkspaceAppChange(_ notification: Notification) {
        // Brief debounce so Antigravity restart doesn't flicker
        debounceWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.syncVisibilityWithAntigravity(immediateFetch: true)
        }
        debounceWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
    }

    @objc private func handleSystemWake(_ notification: Notification) {
        syncVisibilityWithAntigravity(immediateFetch: true)
    }

    @objc private func handleScreenChange(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.updateStatusButton()
        }
    }

    private func syncVisibilityWithAntigravity(immediateFetch: Bool) {
        if isAntigravityRunning() {
            let justShown = (statusItem == nil)
            if statusItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
                item.autosaveName = "AntigravityQuotaBarItem"
                let menu = NSMenu()
                menu.delegate = self
                item.menu = menu
                statusItem = item
                updateStatusButton()
                rebuildMenu()
            }
            restartPollTimerIfActive()
            if justShown || immediateFetch {
                fetchQuota()
            }
        } else {
            // Antigravity is closed -> completely hide menu bar icon and stop polling
            pollTimer?.invalidate()
            pollTimer = nil
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
        }
    }

    private func restartPollTimerIfActive() {
        pollTimer?.invalidate()
        pollTimer = nil
        guard statusItem != nil, refreshIntervalSec > 0 else { return }
        pollTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(refreshIntervalSec), repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.isAntigravityRunning() {
                self.fetchQuota()
            } else {
                self.syncVisibilityWithAntigravity(immediateFetch: false)
            }
        }
    }

    // MARK: - Quota Fetching via Official `agy usage --json`

    private func resolveAgyPath() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
        ]
        for path in candidates {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    @objc private func manualRefresh() {
        fetchQuota()
    }

    private func fetchQuota() {
        guard !isFetching else { return }
        guard let agyPath = resolveAgyPath() else {
            lastError = "未找到 ~/.local/bin/agy"
            updateStatusButton()
            rebuildMenu()
            return
        }

        isFetching = true
        updateStatusButton()

        DispatchQueue.global(qos: .utility).async { [weak self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: agyPath)
            process.arguments = ["usage", "--json"]

            var env = ProcessInfo.processInfo.environment
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            let existingPath = env["PATH"] ?? "/usr/bin:/bin"
            if !existingPath.contains("\(home)/.local/bin") {
                env["PATH"] = "\(home)/.local/bin:\(existingPath)"
            }
            process.environment = env

            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            do {
                try process.run()
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()

                if process.terminationStatus != 0 {
                    let errStr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    DispatchQueue.main.async {
                        self?.isFetching = false
                        self?.lastError = errStr.isEmpty ? "agy 返回错误码 \(process.terminationStatus)" : String(errStr.suffix(120))
                        self?.updateStatusButton()
                        self?.rebuildMenu()
                    }
                    return
                }

                let decoded = try JSONDecoder().decode(AgyUsageRoot.self, from: outData)
                let newGroups = decoded.command?.data?.groups ?? []

                DispatchQueue.main.async {
                    self?.isFetching = false
                    self?.groups = newGroups
                    self?.lastUpdated = Date()
                    self?.lastError = nil
                    self?.updateStatusButton()
                    self?.rebuildMenu()
                }
            } catch {
                DispatchQueue.main.async {
                    self?.isFetching = false
                    self?.lastError = error.localizedDescription
                    self?.updateStatusButton()
                    self?.rebuildMenu()
                }
            }
        }
    }

    // MARK: - Status Bar Rendering

    private func windowFractions(_ grp: AgyQuotaGroup?) -> (fiveH: Double?, weekly: Double?) {
        guard let g = grp, !g.buckets.isEmpty else { return (nil, nil) }
        let fiveH = g.buckets.first { $0.window == "5h" }?.remaining_fraction
        let weekly = g.buckets.first { $0.window == "weekly" }?.remaining_fraction
        return (fiveH, weekly)
    }

    private func formatCompactInt(_ percent: Double) -> String {
        let clamped = max(0.0, min(100.0, percent))
        return String(format: "%.0f%%", clamped.rounded())
    }

    private func formatCompactIntNoPct(_ percent: Double) -> String {
        let clamped = max(0.0, min(100.0, percent))
        return String(format: "%.0f", clamped.rounded())
    }

    private func updateStatusButton() {
        guard let button = statusItem?.button else { return }

        if groups.isEmpty {
            let color = lastError != nil ? NSColor.systemRed : NSColor.systemGray
            button.image = drawDoubleProgressRingImage(
                outerFraction: 1.0,
                outerColor: color,
                innerFraction: 1.0,
                innerColor: color
            )
            button.imagePosition = .imageLeading
            let fallback = isFetching ? " …" : (lastError != nil ? " !" : " —")
            button.attributedTitle = NSAttributedString(string: fallback, attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.labelColor,
            ])
            button.toolTip = lastError.map { "Antigravity Quota Bar - 错误: \($0)" } ?? "Antigravity 实时额度"
            return
        }

        let gemini = groups.first { $0.name.lowercased().contains("gemini") } ?? groups.first
        let other = groups.first { !$0.name.lowercased().contains("gemini") }

        let gWin = windowFractions(gemini)
        let cWin = windowFractions(other)

        let g5h = gWin.fiveH ?? gWin.weekly ?? 1.0
        let g7d = gWin.weekly

        let outerColor = lastError != nil ? NSColor.systemRed : quotaColor(for: g5h * 100)
        let innerColor = g7d.map { lastError != nil ? NSColor.systemRed : quotaColor(for: $0 * 100) }

        switch displayStyle {
        case .compact:
            if let w = g7d, gWin.fiveH != nil {
                button.image = drawStackedStatusImage(
                    outerFraction: g5h,
                    outerColor: outerColor,
                    innerFraction: w,
                    innerColor: innerColor,
                    topText: "5h \(formatCompactInt(g5h * 100))",
                    bottomText: "7d \(formatCompactInt(w * 100))"
                )
                button.imagePosition = .imageOnly
                button.title = ""
            } else {
                button.image = drawDoubleProgressRingImage(
                    outerFraction: g5h,
                    outerColor: outerColor,
                    innerFraction: g7d,
                    innerColor: innerColor
                )
                button.imagePosition = .imageLeading
                button.attributedTitle = NSAttributedString(string: " \(formatPercent(g5h * 100))", attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                    .foregroundColor: NSColor.labelColor,
                ])
            }

        case .dual:
            let topLine: String
            if let f = gWin.fiveH, let w = gWin.weekly {
                topLine = "G \(formatCompactIntNoPct(f * 100))/\(formatCompactIntNoPct(w * 100))%"
            } else {
                topLine = "G \(formatCompactInt(g5h * 100))"
            }
            let bottomLine: String
            if let cf = cWin.fiveH, let cw = cWin.weekly {
                bottomLine = "C \(formatCompactIntNoPct(cf * 100))/\(formatCompactIntNoPct(cw * 100))%"
            } else if let cAny = cWin.fiveH ?? cWin.weekly {
                bottomLine = "C \(formatCompactInt(cAny * 100))"
            } else {
                bottomLine = "7d \(formatCompactInt((g7d ?? g5h) * 100))"
            }
            button.image = drawStackedStatusImage(
                outerFraction: g5h,
                outerColor: outerColor,
                innerFraction: g7d,
                innerColor: innerColor,
                topText: topLine,
                bottomText: bottomLine
            )
            button.imagePosition = .imageOnly
            button.title = ""

        case .wide:
            button.image = drawDoubleProgressRingImage(
                outerFraction: g5h,
                outerColor: outerColor,
                innerFraction: g7d,
                innerColor: innerColor
            )
            button.imagePosition = .imageLeading
            let wideText: String
            if let w = g7d, gWin.fiveH != nil {
                wideText = " 5h \(formatPercent(g5h * 100)) · 7d \(formatPercent(w * 100))"
            } else {
                wideText = " \(formatPercent(g5h * 100))"
            }
            button.attributedTitle = NSAttributedString(string: wideText, attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.labelColor,
            ])

        case .minimal:
            button.image = drawDoubleProgressRingImage(
                outerFraction: g5h,
                outerColor: outerColor,
                innerFraction: g7d,
                innerColor: innerColor
            )
            button.imagePosition = .imageLeading
            let eff = min(g5h, g7d ?? 1.0)
            button.attributedTitle = NSAttributedString(string: " \(formatCompactInt(eff * 100))", attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor.labelColor,
            ])

        case .iconOnly:
            button.image = drawDoubleProgressRingImage(
                outerFraction: g5h,
                outerColor: outerColor,
                innerFraction: g7d,
                innerColor: innerColor
            )
            button.imagePosition = .imageOnly
            button.title = ""
        }

        if let err = lastError {
            button.toolTip = "Antigravity Quota Bar - 错误: \(err)"
        } else {
            button.toolTip = "Antigravity 实时额度（外环 5h · 内环 7d，点击查看详情）"
        }
    }

    // MARK: - Dropdown Menu Construction

    func menuWillOpen(_ menu: NSMenu) {
        rebuildMenu()
    }

    private func rebuildMenu() {
        guard let menu = statusItem?.menu else { return }
        menu.removeAllItems()

        let subtitle: String
        if isFetching && lastUpdated == nil {
            subtitle = "正在读取官方配额…"
        } else if let err = lastError {
            subtitle = "同步失败：\(err)"
        } else if let ts = lastUpdated {
            let fmt = DateFormatter()
            fmt.dateFormat = "HH:mm:ss"
            let autoText = refreshIntervalSec > 0 ? "每 \(refreshIntervalSec)s 自动刷新" : "仅手动刷新"
            subtitle = "上次同步 \(fmt.string(from: ts)) · \(autoText)"
        } else {
            subtitle = "等待同步…"
        }

        let headerItem = NSMenuItem()
        headerItem.view = HeaderStatusMenuView(subtitle: subtitle)
        menu.addItem(headerItem)

        if groups.isEmpty {
            let emptyItem = NSMenuItem(title: lastError ?? "暂无配额数据", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for grp in groups {
                let cardItem = NSMenuItem()
                cardItem.view = QuotaCardMenuView(group: grp)
                menu.addItem(cardItem)
            }
        }

        menu.addItem(NSMenuItem.separator())

        // Manual refresh
        let refreshItem = NSMenuItem(title: isFetching ? "正在刷新…" : "立即刷新", action: #selector(manualRefresh), keyEquivalent: "r")
        refreshItem.target = self
        refreshItem.isEnabled = !isFetching
        menu.addItem(refreshItem)

        // Refresh interval submenu
        let intervalMenu = NSMenu()
        for (title, sec) in [("每 30 秒", 30), ("每 60 秒（默认）", 60), ("每 2 分钟", 120), ("仅手动刷新", 0)] {
            let mi = NSMenuItem(title: title, action: #selector(selectInterval(_:)), keyEquivalent: "")
            mi.target = self
            mi.tag = sec
            mi.state = (refreshIntervalSec == sec) ? .on : .off
            intervalMenu.addItem(mi)
        }
        let intervalRoot = NSMenuItem(title: "自动刷新频率", action: nil, keyEquivalent: "")
        intervalRoot.submenu = intervalMenu
        menu.addItem(intervalRoot)

        // Display style submenu
        let styleMenu = NSMenu()
        for (title, style) in [
            ("双行紧凑：5h / 7d（推荐，适配刘海屏）", DisplayStyle.compact),
            ("双行全组：G + C（适配刘海屏）", DisplayStyle.dual),
            ("单行双窗：5h · 7d（适合外接大屏）", DisplayStyle.wide),
            ("极简单数（仅显示较低值）", DisplayStyle.minimal),
            ("仅显示双圆环图标", DisplayStyle.iconOnly),
        ] {
            let mi = NSMenuItem(title: title, action: #selector(selectStyle(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = style.rawValue
            mi.state = (displayStyle == style) ? .on : .off
            styleMenu.addItem(mi)
        }
        let styleRoot = NSMenuItem(title: "菜单栏显示样式", action: nil, keyEquivalent: "")
        styleRoot.submenu = styleMenu
        menu.addItem(styleRoot)

        // Auto-start LaunchAgent toggle
        let launchItem = NSMenuItem(
            title: "登录时后台自动启停（随 Antigravity 显隐）",
            action: #selector(toggleLaunchAgent),
            keyEquivalent: ""
        )
        launchItem.target = self
        launchItem.state = isLaunchAgentInstalled() ? .on : .off
        menu.addItem(launchItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "完全退出监控", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func selectInterval(_ sender: NSMenuItem) {
        refreshIntervalSec = sender.tag
    }

    @objc private func selectStyle(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let style = DisplayStyle(rawValue: raw) {
            displayStyle = style
        }
    }

    private func launchAgentURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    private func isLaunchAgentInstalled() -> Bool {
        FileManager.default.fileExists(atPath: launchAgentURL().path)
    }

    @objc private func toggleLaunchAgent() {
        let plistURL = launchAgentURL()
        if isLaunchAgentInstalled() {
            try? FileManager.default.removeItem(at: plistURL)
        } else {
            let execPath = Bundle.main.executablePath ?? ProcessInfo.processInfo.arguments[0]
            let plist: [String: Any] = [
                "Label": launchAgentLabel,
                "ProgramArguments": [execPath],
                "RunAtLoad": true,
                "KeepAlive": false,
            ]
            try? FileManager.default.createDirectory(at: plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
                try? data.write(to: plistURL)
            }
        }
        rebuildMenu()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}

// MARK: - Entry Point

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = QuotaBarAppDelegate()
app.delegate = delegate
app.run()
