import AppKit
import Combine
import SwiftUI

// A click requests a change. Only samples from the current input confirm On.
enum MicDisplay: Equatable {
    case off, requesting, starting, on, pausing, unavailable(String), failed(String)

    var label: String {
        switch self {
        case .on: return "On"
        case .requesting, .starting, .pausing: return "…"
        default: return "Off"
        }
    }
    // A first audio buffer can land between mouse down and mouse up. Cancelling
    // startup still means pause, but a stale click must never start a new session.
    func canAct(on current: MicDisplay) -> Bool {
        self == current || (self == .requesting && current == .starting) ||
            ((self == .requesting || self == .starting) && current == .on)
    }
    var help: String {
        switch self {
        case .off: return "Start listening"
        case .on: return "Pause listening"
        case .requesting, .starting: return "Starting microphone. Click to cancel"
        case .pausing: return "Pausing microphone"
        case .unavailable(let reason): return reason + " Open Spoken Notes Local"
        case .failed(let reason): return reason + " Click to retry"
        }
    }
}

// Track the notebook's own close notification. Minimising or hiding it is safe.
struct NotebookWindow: NSViewRepresentable {
    let panel: MicrophonePanel
    let enabled: Bool

    final class Probe: NSView {
        weak var panel: MicrophonePanel?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { panel?.attach(to: window) }
        }
    }

    func makeNSView(context: Context) -> Probe {
        let probe = Probe()
        probe.panel = panel
        return probe
    }

    func updateNSView(_ view: Probe, context: Context) {
        panel.isEnabled = enabled
    }
}

@MainActor final class MicrophonePanel: NSPanel {
    static let size = NSSize(width: 72, height: 32)
    private let defaults: UserDefaults
    private let model: Controller
    private weak var notebook: NSWindow?
    private let control = MicButton(frame: NSRect(origin: .zero, size: size))
    private var changes: AnyCancellable?
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    var isEnabled = false {
        didSet { if isEnabled != oldValue { updateVisibility() } }
    }

    init(model: Controller, defaults: UserDefaults = .standard) {
        self.model = model
        self.defaults = defaults
        super.init(contentRect: control.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        title = "Spoken Notes Local microphone"
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
        isExcludedFromWindowsMenu = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        contentView = control
        control.moved = { [weak self] in self?.place(remember: true) }
        control.pressed = { [weak self] shown in
            guard let self, self.isEnabled, let notebook = self.notebook,
                  shown.canAct(on: model.display) else { return }
            switch shown {
            case .off, .failed: model.start()
            case .on, .requesting, .starting: model.pause()
            case .pausing: break
            case .unavailable:
                NSApp.activate(ignoringOtherApps: true)
                if notebook.isMiniaturized { notebook.deminiaturize(nil) }
                notebook.makeKeyAndOrderFront(nil)
            }
        }
        control.render(model.display)
        changes = Publishers.CombineLatest3(model.$capture, model.$selected, model.$playing)
            .receive(on: DispatchQueue.main)
            .map { _ in model.display }
            .removeDuplicates()
            .sink { [weak self] in self?.control.render($0) }
        NotificationCenter.default.addObserver(self, selector: #selector(displaysChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func attach(to window: NSWindow) {
        guard notebook !== window else { return }
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.willCloseNotification, object: notebook)
        notebook = window
        center.addObserver(self, selector: #selector(notebookClosed),
                           name: NSWindow.willCloseNotification, object: window)
        updateVisibility()
    }

    @objc private func notebookClosed() {
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: notebook)
        notebook = nil
        updateVisibility()
        model.close()
    }

    private func updateVisibility() {
        if isEnabled && notebook != nil { place(); orderFrontRegardless() } else { orderOut(nil) }
    }

    @objc private func displaysChanged() { if isVisible { place() } }

    private func place(remember: Bool = false) {
        let screens = NSScreen.screens.map(\.visibleFrame)
        guard let primary = screens.first else { return }
        let saved = defaults.string(forKey: "floatingMicrophoneOrigin").map(NSPointFromString)
        let origin = remember ? frame.origin : saved
        let point = Self.position(origin, screens: screens, primary: primary)
        setFrameOrigin(point)
        if remember { defaults.set(NSStringFromPoint(point), forKey: "floatingMicrophoneOrigin") }
    }

    static func position(_ origin: NSPoint?, screens: [NSRect], primary: NSRect) -> NSPoint {
        let fallback = NSPoint(x: primary.maxX - size.width - 24, y: primary.minY + 24)
        guard let origin else { return fallback }
        let rect = NSRect(origin: origin, size: size)
        func area(_ frame: NSRect) -> CGFloat {
            let overlap = frame.intersection(rect)
            return overlap.isNull ? 0 : overlap.width * overlap.height
        }
        guard let screen = screens.max(by: { area($0) < area($1) }), area(screen) > 0 else {
            return fallback
        }
        return NSPoint(x: min(max(origin.x, screen.minX), screen.maxX - size.width),
                       y: min(max(origin.y, screen.minY), screen.maxY - size.height))
    }
}

@MainActor final class MicButton: NSButton {
    var pressed: ((MicDisplay) -> Void)?
    var moved: (() -> Void)?
    private(set) var display = MicDisplay.off
    private var down: (mouse: NSPoint, origin: NSPoint, display: MicDisplay)?
    private var dragging = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        isBordered = false
        title = ""
        target = self
        action = #selector(toggle)
        setAccessibilityIdentifier("SpokenNotesLocalMicrophone")
        render(.off)
    }
    required init?(coder: NSCoder) { fatalError("Created in code") }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var acceptsFirstResponder: Bool { false }
    @objc private func toggle() {
        if display != .pausing { pressed?(display) }
    }
    override func accessibilityPerformPress() -> Bool {
        guard display != .pausing else { return false }
        toggle()
        return true
    }

    func render(_ value: MicDisplay) {
        display = value
        let status = value.label == "…" ? value.help : "Microphone " + value.label
        setAccessibilityLabel("Spoken Notes, " + status)
        setAccessibilityHelp(value.help)
        toolTip = "Spoken Notes · " + value.help + " · Drag to move"
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        down = (window.convertPoint(toScreen: event.locationInWindow), window.frame.origin, display)
        dragging = false
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let down, let window else { return }
        let point = window.convertPoint(toScreen: event.locationInWindow)
        let dx = point.x - down.mouse.x, dy = point.y - down.mouse.y
        guard dragging || hypot(dx, dy) >= 4 else { return }
        dragging = true
        window.setFrameOrigin(NSPoint(x: down.origin.x + dx, y: down.origin.y + dy))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let down else { return }
        defer { self.down = nil; dragging = false; needsDisplay = true }
        if dragging { moved?(); return }
        guard down.display.canAct(on: display), bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        toggle()
    }

    override func draw(_ dirtyRect: NSRect) {
        let ink = NSColor(srgbRed: 18/255, green: 22/255, blue: 28/255, alpha: 1)
        let sky = NSColor(srgbRed: 156/255, green: 203/255, blue: 1, alpha: 1)
        let live = display == .on
        let foreground = live ? ink : sky
        let capsule = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 16, yRadius: 16)
        (live ? sky : ink).setFill()
        capsule.fill()
        foreground.withAlphaComponent(0.32).setStroke()
        capsule.stroke()
        foreground.setFill()
        // The five rounded strokes and recording dot match the Dock artwork.
        for (index, height) in [6, 12, 20, 10, 16].enumerated() {
            let rect = NSRect(x: 10 + CGFloat(index) * 4, y: bounds.midY - CGFloat(height)/2,
                              width: 2.75, height: CGFloat(height))
            NSBezierPath(roundedRect: rect, xRadius: 1.375, yRadius: 1.375).fill()
        }
        let dot = NSBezierPath(ovalIn: NSRect(x: 32, y: bounds.midY - 3.5, width: 7, height: 7))
        if live {
            NSColor(srgbRed: 219/255, green: 33/255, blue: 21/255, alpha: 1).setFill()
            dot.fill()
        } else {
            foreground.setStroke()
            dot.lineWidth = 1.5
            dot.stroke()
        }
        let text = NSAttributedString(string: display.label, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: foreground
        ])
        text.draw(at: NSPoint(x: round(53.5 - text.size().width/2), y: round(bounds.midY - text.size().height/2)))
        if down != nil && !dragging {
            foreground.withAlphaComponent(0.16).setFill()
            capsule.fill()
        }
    }
}
