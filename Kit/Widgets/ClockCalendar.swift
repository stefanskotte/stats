//
//  ClockCalendar.swift
//  Kit
//
//  Created on 14/12/2026
//  Using Swift 5.0
//  Running on macOS 27.2
//

import Cocoa

public enum ClockCalendarBadgeStyle: String {
    case outlined
    case solid
    case off
    
    static let all: [KeyValue_t] = [
        KeyValue_t(key: ClockCalendarBadgeStyle.outlined.rawValue, value: "Outlined"),
        KeyValue_t(key: ClockCalendarBadgeStyle.solid.rawValue, value: "Solid"),
        KeyValue_t(key: "separator", value: "separator"),
        KeyValue_t(key: ClockCalendarBadgeStyle.off.rawValue, value: "Off")
    ]
}

public enum ClockCalendarBadgePosition: String {
    case left
    case right
    
    static let all: [KeyValue_t] = [
        KeyValue_t(key: ClockCalendarBadgePosition.left.rawValue, value: "Left"),
        KeyValue_t(key: ClockCalendarBadgePosition.right.rawValue, value: "Right")
    ]
}

public enum ClockCalendarTextWeight: String {
    case regular
    case medium
    case bold
    
    static let all: [KeyValue_t] = [
        KeyValue_t(key: ClockCalendarTextWeight.regular.rawValue, value: "Regular"),
        KeyValue_t(key: ClockCalendarTextWeight.medium.rawValue, value: "Medium"),
        KeyValue_t(key: ClockCalendarTextWeight.bold.rawValue, value: "Bold")
    ]
    
    var value: NSFont.Weight {
        switch self {
        case .regular: return .regular
        case .medium: return .medium
        case .bold: return .bold
        }
    }
}

public class ClockCalendarWidget: WidgetWrapper, NSTextFieldDelegate {
    public static let defaultTextFormat: String = "HH:mm"
    public static let textSizes: [Int] = [11, 12, 13, 14, 15]
    
    private var badgeStyle: ClockCalendarBadgeStyle = .outlined
    private var weekdayState: Bool = true
    private var monthState: Bool = true
    private var badgeFormat: String = ""
    private var badgePosition: ClockCalendarBadgePosition = .left
    private var textFormat: String = ClockCalendarWidget.defaultTextFormat
    private var secondLineFormat: String = ""
    private var textSize: Int = 13
    private var textWeight: ClockCalendarTextWeight = .regular
    
    private var date: Date
    private var badge: String = ""
    private var lines: [String] = []
    
    private let badgeFormatter = DateFormatter()
    private let textFormatter = DateFormatter()
    private let secondLineFormatter = DateFormatter()
    private var formattersKey: String = ""
    
    private let badgeHeight: CGFloat = 16
    private let badgeMargin: CGFloat = 4
    private let badgeMinWidth: CGFloat = 17
    private let sideMargin: CGFloat = 2
    private let gap: CGFloat = 4
    
    private let badgeFont: NSFont = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
    private let twoLinesTextSize: CGFloat = 10
    private let twoLinesSpacing: CGFloat = 3
    
    private struct Content {
        let badge: String
        let solid: Bool
        let badgeOnRight: Bool
        let lines: [String]
        let font: NSFont
    }
    
    private var storeKey: String { "\(self.title)_\(self.type.rawValue)" }
    
    public init(title: String, preview: Bool = false) {
        // fixed date for the preview: Monday, 23 March 2026 13:45
        self.date = preview ? (Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 3, day: 23, hour: 13, minute: 45)) ?? Date()) : Date()
        
        super.init(.clockCalendar, title: title, frame: CGRect(
            x: 0,
            y: Constants.Widget.margin.y,
            width: Constants.Widget.width,
            height: Constants.Widget.height - (2*Constants.Widget.margin.y)
        ))
        
        if !preview {
            self.badgeStyle = ClockCalendarBadgeStyle(rawValue: Store.shared.string(key: "\(self.storeKey)_badge", defaultValue: self.badgeStyle.rawValue)) ?? .outlined
            self.weekdayState = Store.shared.bool(key: "\(self.storeKey)_weekday", defaultValue: self.weekdayState)
            self.monthState = Store.shared.bool(key: "\(self.storeKey)_month", defaultValue: self.monthState)
            self.badgeFormat = Store.shared.string(key: "\(self.storeKey)_badgeFormat", defaultValue: self.badgeFormat)
            self.badgePosition = ClockCalendarBadgePosition(rawValue: Store.shared.string(key: "\(self.storeKey)_badgePosition", defaultValue: self.badgePosition.rawValue)) ?? .left
            self.textFormat = Store.shared.string(key: "\(self.storeKey)_format", defaultValue: self.textFormat)
            self.secondLineFormat = Store.shared.string(key: "\(self.storeKey)_secondLineFormat", defaultValue: self.secondLineFormat)
            let textSize = Store.shared.int(key: "\(self.storeKey)_textSize", defaultValue: self.textSize)
            self.textSize = ClockCalendarWidget.textSizes.contains(textSize) ? textSize : 13
            self.textWeight = ClockCalendarTextWeight(rawValue: Store.shared.string(key: "\(self.storeKey)_textWeight", defaultValue: self.textWeight.rawValue)) ?? .regular
        }
        
        let content = self.queue.sync { () -> Content in
            _ = self.format()
            return self.content()
        }
        let width = self.contentWidth(content)
        if width > 0 {
            self.setFrameSize(NSSize(width: width, height: self.frame.height))
            self.shadowSize = self.frame.size
        }
    }
    
    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Formatting
    
    // With an ISO 8601 system calendar DateFormatter omits the day of the week, so the Gregorian calendar is set explicitly.
    public static func gregorian(_ locale: Locale) -> Locale {
        var components = Locale.components(fromIdentifier: locale.identifier)
        components["calendar"] = "gregorian"
        return Locale(identifier: Locale.identifier(fromComponents: components))
    }
    
    // Order of the elements follows the region.
    public static func badgeFormat(weekday: Bool, month: Bool, locale: Locale) -> String {
        guard weekday || month else { return "d" }
        let template = "d" + (month ? "MMM" : "") + (weekday ? "EEE" : "")
        return DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: ClockCalendarWidget.gregorian(locale)) ?? "d"
    }
    
    // Must be called on the queue. Returns true if something visible has changed.
    private func format() -> Bool {
        let locale = Locale.current
        let key = "\(locale.identifier)|\(self.weekdayState)|\(self.monthState)|\(self.badgeFormat)|\(self.textFormat)|\(self.secondLineFormat)"
        if self.formattersKey != key {
            let gregorian = ClockCalendarWidget.gregorian(locale)
            self.badgeFormatter.locale = gregorian
            self.badgeFormatter.dateFormat = self.isBlank(self.badgeFormat)
                ? ClockCalendarWidget.badgeFormat(weekday: self.weekdayState, month: self.monthState, locale: locale)
                : self.badgeFormat
            self.textFormatter.locale = gregorian
            self.textFormatter.dateFormat = self.textFormat
            self.secondLineFormatter.locale = gregorian
            self.secondLineFormatter.dateFormat = self.secondLineFormat
            self.formattersKey = key
        }
        self.badgeFormatter.timeZone = .autoupdatingCurrent
        self.textFormatter.timeZone = .autoupdatingCurrent
        self.secondLineFormatter.timeZone = .autoupdatingCurrent
        
        let badge = self.badgeStyle == .off ? "" : self.badgeFormatter.string(from: self.date)
        var lines: [String] = []
        if !self.isBlank(self.textFormat) {
            lines.append(self.textFormatter.string(from: self.date))
        }
        if !self.isBlank(self.secondLineFormat) {
            lines.append(self.secondLineFormatter.string(from: self.date))
        }
        
        guard self.badge != badge || self.lines != lines else { return false }
        self.badge = badge
        self.lines = lines
        return true
    }
    
    private func isBlank(_ format: String) -> Bool {
        format.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    // Must be called on the queue.
    private func content() -> Content {
        let size = self.lines.count > 1 ? self.twoLinesTextSize : CGFloat(self.textSize)
        return Content(
            badge: self.badge,
            solid: self.badgeStyle == .solid,
            badgeOnRight: self.badgePosition == .right,
            lines: self.lines,
            font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: self.textWeight.value)
        )
    }
    
    public func setValue(_ date: Date) {
        let updated = self.queue.sync { () -> Bool in
            self.date = date
            return self.format()
        }
        guard updated else { return }
        self.redraw()
    }
    
    // MARK: - Drawing
    
    private func badgeWidth(_ badge: String) -> CGFloat {
        guard !badge.isEmpty else { return 0 }
        return max(badge.widthOfString(usingFont: self.badgeFont).rounded(.up) + self.badgeMargin*2, self.badgeMinWidth)
    }
    
    private func textWidth(_ content: Content) -> CGFloat {
        content.lines.map { $0.widthOfString(usingFont: content.font).rounded(.up) }.max() ?? 0
    }
    
    private func contentWidth(_ content: Content) -> CGFloat {
        let widths = [self.badgeWidth(content.badge), self.textWidth(content)].filter { $0 > 0 }
        guard !widths.isEmpty else { return 0 }
        return self.sideMargin*2 + widths.reduce(0, +) + self.gap*CGFloat(widths.count - 1)
    }
    
    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        let content = self.queue.sync { self.content() }
        let width = self.contentWidth(content)
        guard width > 0 else {
            self.setWidth(0)
            return
        }
        
        let badgeWidth = self.badgeWidth(content.badge)
        let textWidth = self.textWidth(content)
        var badgeX = self.sideMargin
        var textX = self.sideMargin
        if badgeWidth > 0 && textWidth > 0 {
            if content.badgeOnRight {
                badgeX += textWidth + self.gap
            } else {
                textX += badgeWidth + self.gap
            }
        }
        
        if badgeWidth > 0 {
            let rect = CGRect(x: badgeX, y: (self.bounds.height - self.badgeHeight)/2, width: badgeWidth, height: self.badgeHeight)
            self.drawBadge(content.badge, in: rect, solid: content.solid)
        }
        self.drawLines(content, x: textX, width: textWidth)
        
        self.setWidth(width)
    }
    
    // the lines are aligned to the badge
    private func drawLines(_ content: Content, x: CGFloat, width: CGFloat) {
        let lineHeight = content.font.capHeight + self.twoLinesSpacing
        let blockHeight = lineHeight*CGFloat(content.lines.count) - self.twoLinesSpacing
        let bottom = (self.bounds.height - blockHeight)/2
        
        for (i, line) in content.lines.reversed().enumerated() {
            let offset = content.badgeOnRight ? width - line.widthOfString(usingFont: content.font) : 0
            self.drawText(line, font: content.font, x: x + offset, baseline: bottom + lineHeight*CGFloat(i))
        }
    }
    
    private func drawBadge(_ badge: String, in rect: CGRect, solid: Bool) {
        let textX = rect.minX + (rect.width - badge.widthOfString(usingFont: self.badgeFont))/2
        let baseline = (self.bounds.height - self.badgeFont.capHeight)/2
        
        guard solid else {
            NSColor.textColor.setStroke()
            let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 3.5, yRadius: 3.5)
            path.lineWidth = 1
            path.stroke()
            self.drawText(badge, font: self.badgeFont, x: textX, baseline: baseline)
            return
        }
        
        // cut the text out of the filled badge, so the menu bar is visible through it
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        NSColor.textColor.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).fill()
        context.setBlendMode(.destinationOut)
        self.drawText(badge, font: self.badgeFont, x: textX, baseline: baseline)
        context.endTransparencyLayer()
        context.restoreGState()
    }
    
    private func drawText(_ value: String, font: NSFont, x: CGFloat, baseline: CGFloat) {
        // without line fragment origin the rect origin is the baseline, rounded because the text is snapped down to a whole point
        NSAttributedString(string: value, attributes: [
            .font: font,
            .foregroundColor: NSColor.textColor
        ]).draw(with: CGRect(x: x, y: baseline.rounded(), width: 0, height: 0), options: [])
    }
    
    // MARK: - Settings
    
    public override func settings() -> NSView {
        let view = SettingsContainerView()
        
        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Date badge"), component: self.selectView(
                action: #selector(self.changeBadgeStyle),
                items: ClockCalendarBadgeStyle.all,
                selected: self.badgeStyle.rawValue
            )),
            PreferencesRow(localizedString("Badge position"), component: self.selectView(
                action: #selector(self.changeBadgePosition),
                items: ClockCalendarBadgePosition.all,
                selected: self.badgePosition.rawValue
            )),
            PreferencesRow(localizedString("Show day of the week"), component: self.switchView(
                action: #selector(self.toggleWeekday),
                state: self.weekdayState
            )),
            PreferencesRow(localizedString("Show month"), component: self.switchView(
                action: #selector(self.toggleMonth),
                state: self.monthState
            )),
            PreferencesRow(
                localizedString("Badge format"),
                localizedString("Replaces the day of the week and month options."),
                component: self.formatField(id: "badgeFormat", value: self.badgeFormat, placeholder: localizedString("Automatic"))
            )
        ]))
        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(
                localizedString("Text format"),
                localizedString("Leave empty to show only the badge."),
                component: self.formatField(id: "format", value: self.textFormat, placeholder: ClockCalendarWidget.defaultTextFormat)
            ),
            PreferencesRow(
                localizedString("Second line format"),
                localizedString("Two lines always use a small text size."),
                component: self.formatField(id: "secondLineFormat", value: self.secondLineFormat, placeholder: "EEE d MMM")
            ),
            PreferencesRow(localizedString("Text size"), component: self.selectView(
                action: #selector(self.changeTextSize),
                items: ClockCalendarWidget.textSizes.map { KeyValue_t(key: "\($0)", value: "\($0)") },
                selected: "\(self.textSize)"
            )),
            PreferencesRow(localizedString("Text weight"), component: self.selectView(
                action: #selector(self.changeTextWeight),
                items: ClockCalendarTextWeight.all,
                selected: self.textWeight.rawValue
            ))
        ]))
        
        return view
    }
    
    private func formatField(id: String, value: String, placeholder: String) -> NSView {
        let field = NSTextField()
        field.identifier = NSUserInterfaceItemIdentifier(id)
        field.widthAnchor.constraint(equalToConstant: 180).isActive = true
        field.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        field.usesSingleLineMode = true
        field.maximumNumberOfLines = 1
        field.focusRingType = .none
        field.stringValue = value
        field.placeholderString = placeholder
        field.delegate = self
        
        let help = NSButton()
        help.bezelStyle = .helpButton
        help.title = ""
        help.action = #selector(self.openFormatHelp)
        help.target = self
        help.toolTip = localizedString("Help with datetime format")
        
        let view = NSStackView(views: [field, help])
        view.orientation = .horizontal
        view.spacing = 4
        return view
    }
    
    private func update(_ change: () -> Void) {
        self.queue.sync {
            change()
            _ = self.format()
        }
        self.redraw()
    }
    
    @objc private func changeBadgeStyle(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String, let style = ClockCalendarBadgeStyle(rawValue: key) else { return }
        self.update { self.badgeStyle = style }
        Store.shared.set(key: "\(self.storeKey)_badge", value: key)
    }
    
    @objc private func changeBadgePosition(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String, let position = ClockCalendarBadgePosition(rawValue: key) else { return }
        self.update { self.badgePosition = position }
        Store.shared.set(key: "\(self.storeKey)_badgePosition", value: key)
    }
    
    @objc private func changeTextSize(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String, let size = Int(key) else { return }
        self.update { self.textSize = size }
        Store.shared.set(key: "\(self.storeKey)_textSize", value: size)
    }
    
    @objc private func changeTextWeight(_ sender: NSMenuItem) {
        guard let key = sender.representedObject as? String, let weight = ClockCalendarTextWeight(rawValue: key) else { return }
        self.update { self.textWeight = weight }
        Store.shared.set(key: "\(self.storeKey)_textWeight", value: key)
    }
    
    @objc private func toggleWeekday(_ sender: NSControl) {
        let state = controlState(sender)
        self.update { self.weekdayState = state }
        Store.shared.set(key: "\(self.storeKey)_weekday", value: state)
    }
    
    @objc private func toggleMonth(_ sender: NSControl) {
        let state = controlState(sender)
        self.update { self.monthState = state }
        Store.shared.set(key: "\(self.storeKey)_month", value: state)
    }
    
    @objc private func openFormatHelp() {
        NSWorkspace.shared.open(URL(string: "https://www.nsdateformatter.com")!)
    }
    
    public func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField, let id = field.identifier?.rawValue else { return }
        let value = field.stringValue
        self.update {
            switch id {
            case "badgeFormat": self.badgeFormat = value
            case "secondLineFormat": self.secondLineFormat = value
            default: self.textFormat = value
            }
        }
        Store.shared.set(key: "\(self.storeKey)_\(id)", value: value)
    }
}
