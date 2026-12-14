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

public class ClockCalendarWidget: WidgetWrapper, NSTextFieldDelegate {
    public static let defaultTextFormat: String = "HH:mm"
    
    private var badgeStyle: ClockCalendarBadgeStyle = .outlined
    private var weekdayState: Bool = true
    private var monthState: Bool = true
    private var textFormat: String = ClockCalendarWidget.defaultTextFormat
    
    private var date: Date
    private var badge: String = ""
    private var text: String = ""
    
    private let badgeFormatter = DateFormatter()
    private let textFormatter = DateFormatter()
    private var formattersKey: String = ""
    
    private let badgeHeight: CGFloat = 16
    private let badgeMargin: CGFloat = 4
    private let badgeMinWidth: CGFloat = 17
    private let sideMargin: CGFloat = 2
    private let gap: CGFloat = 4
    
    private let badgeFont: NSFont = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
    private let textFont: NSFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
    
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
            self.textFormat = Store.shared.string(key: "\(self.storeKey)_format", defaultValue: self.textFormat)
        }
        
        self.queue.sync { _ = self.format() }
        let width = self.contentWidth(badge: self.badge, text: self.text)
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
        let key = "\(locale.identifier)|\(self.weekdayState)|\(self.monthState)|\(self.textFormat)"
        if self.formattersKey != key {
            let gregorian = ClockCalendarWidget.gregorian(locale)
            self.badgeFormatter.locale = gregorian
            self.badgeFormatter.dateFormat = ClockCalendarWidget.badgeFormat(weekday: self.weekdayState, month: self.monthState, locale: locale)
            self.textFormatter.locale = gregorian
            self.textFormatter.dateFormat = self.textFormat
            self.formattersKey = key
        }
        self.badgeFormatter.timeZone = .autoupdatingCurrent
        self.textFormatter.timeZone = .autoupdatingCurrent
        
        let badge = self.badgeStyle == .off ? "" : self.badgeFormatter.string(from: self.date)
        let isTextEmpty = self.textFormat.trimmingCharacters(in: .whitespaces).isEmpty
        let text = isTextEmpty ? "" : self.textFormatter.string(from: self.date)
        
        guard self.badge != badge || self.text != text else { return false }
        self.badge = badge
        self.text = text
        return true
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
    
    private func contentWidth(badge: String, text: String) -> CGFloat {
        guard !badge.isEmpty || !text.isEmpty else { return 0 }
        var width = self.sideMargin*2 + self.badgeWidth(badge)
        if !text.isEmpty {
            width += text.widthOfString(usingFont: self.textFont).rounded(.up)
            if !badge.isEmpty {
                width += self.gap
            }
        }
        return width
    }
    
    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        
        var badge: String = ""
        var text: String = ""
        var style: ClockCalendarBadgeStyle = .outlined
        self.queue.sync {
            badge = self.badge
            text = self.text
            style = self.badgeStyle
        }
        
        let width = self.contentWidth(badge: badge, text: text)
        guard width > 0 else {
            self.setWidth(0)
            return
        }
        
        var x = self.sideMargin
        if !badge.isEmpty {
            let rect = CGRect(x: x, y: (self.bounds.height - self.badgeHeight)/2, width: self.badgeWidth(badge), height: self.badgeHeight)
            self.drawBadge(badge, in: rect, solid: style == .solid)
            x = rect.maxX + self.gap
        }
        if !text.isEmpty {
            self.drawText(text, font: self.textFont, x: x)
        }
        
        self.setWidth(width)
    }
    
    private func drawBadge(_ badge: String, in rect: CGRect, solid: Bool) {
        let textX = rect.minX + (rect.width - badge.widthOfString(usingFont: self.badgeFont))/2
        
        guard solid else {
            NSColor.textColor.setStroke()
            let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 3.5, yRadius: 3.5)
            path.lineWidth = 1
            path.stroke()
            self.drawText(badge, font: self.badgeFont, x: textX)
            return
        }
        
        // cut the text out of the filled badge, so the menu bar is visible through it
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        NSColor.textColor.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4).fill()
        context.setBlendMode(.destinationOut)
        self.drawText(badge, font: self.badgeFont, x: textX)
        context.endTransparencyLayer()
        context.restoreGState()
    }
    
    private func drawText(_ value: String, font: NSFont, x: CGFloat) {
        // without line fragment origin the rect origin is the baseline, rounded because the text is snapped down to a whole point
        let baseline = ((self.bounds.height - font.capHeight)/2).rounded()
        NSAttributedString(string: value, attributes: [
            .font: font,
            .foregroundColor: NSColor.textColor
        ]).draw(with: CGRect(x: x, y: baseline, width: 0, height: 0), options: [])
    }
    
    // MARK: - Settings
    
    public override func settings() -> NSView {
        let view = SettingsContainerView()
        
        let field = NSTextField()
        field.widthAnchor.constraint(equalToConstant: 180).isActive = true
        field.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        field.usesSingleLineMode = true
        field.maximumNumberOfLines = 1
        field.focusRingType = .none
        field.stringValue = self.textFormat
        field.placeholderString = ClockCalendarWidget.defaultTextFormat
        field.delegate = self
        
        let help = NSButton()
        help.bezelStyle = .helpButton
        help.title = ""
        help.action = #selector(self.openFormatHelp)
        help.target = self
        help.toolTip = localizedString("Help with datetime format")
        
        let format = NSStackView(views: [field, help])
        format.orientation = .horizontal
        format.spacing = 4
        
        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Date badge"), component: self.selectView(
                action: #selector(self.changeBadgeStyle),
                items: ClockCalendarBadgeStyle.all,
                selected: self.badgeStyle.rawValue
            )),
            PreferencesRow(localizedString("Show day of the week"), component: self.switchView(
                action: #selector(self.toggleWeekday),
                state: self.weekdayState
            )),
            PreferencesRow(localizedString("Show month"), component: self.switchView(
                action: #selector(self.toggleMonth),
                state: self.monthState
            ))
        ]))
        view.addArrangedSubview(PreferencesSection([
            PreferencesRow(localizedString("Text format"), localizedString("Leave empty to show only the badge."), component: format)
        ]))
        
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
        guard let field = notification.object as? NSTextField else { return }
        let value = field.stringValue
        self.update { self.textFormat = value }
        Store.shared.set(key: "\(self.storeKey)_format", value: value)
    }
}
