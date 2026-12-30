import AppKit
import AVFoundation
import SwiftUI
import XCTest
@testable import SpokenNotes

// No hardware discovery, permission prompts, playback or real clips.
private final class TestInput: AudioInput {
    var preferred: String? = "synthetic"
    var requests = [(Bool) -> Void]()
    var sessions = [(InputEvent) -> Void]()
    var pauses = 0
    var closes = 0
    func inputs() -> (devices: [AVCaptureDevice], preferred: String?) { ([], preferred) }
    func requestAccess(_ completion: @escaping (Bool) -> Void) { requests.append(completion) }
    func start(id: String, outbox: Outbox, report: @escaping (InputEvent) -> Void) { sessions.append(report) }
    func pause() { pauses += 1 }
    func close() { closes += 1 }
}

final class MicrophonePanelTests: XCTestCase {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private let input = TestInput()

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
        super.tearDown()
    }

    // Allow the input callback and the panel's Combine observer to run in order.
    @MainActor private func settle() async {
        for _ in 0..<2 {
            await withCheckedContinuation { continuation in
                DispatchQueue.main.async { continuation.resume() }
            }
        }
    }

    @MainActor func testPermissionCancellationDenialAndPlayback() async throws {
        let model = Controller(mic: input, box: Outbox(directory: folder))
        XCTAssertEqual(model.display, .off)
        XCTAssertTrue(input.requests.isEmpty)
        model.start()
        model.start()
        XCTAssertEqual(input.requests.count, 1)
        XCTAssertEqual(model.display.label, "…")
        model.pause()
        XCTAssertEqual(model.display, .off)
        model.start()
        try XCTUnwrap(input.requests.first)(true)
        await settle()
        XCTAssertTrue(input.sessions.isEmpty)
        XCTAssertEqual(model.display, .requesting)
        try XCTUnwrap(input.requests.last)(false)
        await settle()
        XCTAssertFalse(model.active)
        XCTAssertTrue(model.display.help.contains("Privacy"))
        XCTAssertEqual(model.display.label, "Off")
        model.playing = "synthetic"
        model.start()
        XCTAssertTrue(model.display.help.contains("playback"))
        model.stopPlayback()
        input.preferred = nil
        model.refresh()
        model.start()
        XCTAssertTrue(model.display.help.contains("Choose a microphone"))
        XCTAssertEqual(input.requests.count, 2)
    }

    @MainActor func testFailureRetryAndStaleSamples() async throws {
        let model = Controller(mic: input, box: Outbox(directory: folder))
        model.start()
        try XCTUnwrap(input.requests.last)(true)
        await settle()
        let previous = try XCTUnwrap(input.sessions.last)
        XCTAssertEqual(model.display, .starting)
        previous(.stopped(error: "Input stopped"))
        await settle()
        XCTAssertEqual(model.display, .failed("Input stopped"))
        XCTAssertEqual(model.display.label, "Off")
        model.start()
        try XCTUnwrap(input.requests.last)(true)
        await settle()
        XCTAssertEqual(input.sessions.count, 2)
        let current = try XCTUnwrap(input.sessions.last)
        previous(.samples(recording: true, level: 1))
        previous(.stopped(error: nil))
        await settle()
        XCTAssertEqual(model.display, .starting)
        XCTAssertEqual(model.level, 0)
        current(.samples(recording: false, level: 0))
        await settle()
        XCTAssertEqual(model.display, .on)
        model.pause()
        current(.samples(recording: true, level: 1))
        model.pause()
        model.start()
        await settle()
        XCTAssertEqual(input.pauses, 1)
        XCTAssertEqual(input.requests.count, 2)
        XCTAssertEqual(model.display, .pausing)
        current(.stopped(error: "Could not save"))
        current(.samples(recording: true, level: 1))
        await settle()
        XCTAssertEqual(model.display, .failed("Could not save"))
        XCTAssertEqual(model.level, 0)
    }

    @MainActor func testVisibleFrameAndDetachedDisplay() {
        let main = NSRect(x: 0, y: 74, width: 1512, height: 856)
        let left = NSRect(x: -1920, y: 0, width: 1920, height: 1050)
        let fallback = MicrophonePanel.position(nil, screens: [main], primary: main)
        XCTAssertEqual(fallback.x + MicrophonePanel.size.width, main.maxX - 24)
        XCTAssertEqual(fallback.y, main.minY + 24)
        let clipped = NSPoint(x: -1930, y: 1030)
        let point = MicrophonePanel.position(clipped, screens: [main, left], primary: main)
        XCTAssertEqual(point, NSPoint(x: left.minX, y: left.maxY - MicrophonePanel.size.height))
        XCTAssertEqual(MicrophonePanel.position(point, screens: [main], primary: main), fallback)
    }

    @MainActor func testSwitchAndNotebookLifecycle() async throws {
        _ = NSApplication.shared
        let model = Controller(mic: input, box: Outbox(directory: folder))
        let panel = MicrophonePanel(model: model)
        panel.alphaValue = 0
        panel.ignoresMouseEvents = true
        let button = try XCTUnwrap(panel.contentView as? MicButton)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { panel.orderOut(nil) }
        let host = NSHostingView(rootView: NotebookWindow(panel: panel, enabled: true))
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        await settle()
        XCTAssertTrue(panel.isVisible)
        XCTAssertTrue(input.requests.isEmpty)
        XCTAssertTrue(button.accessibilityPerformPress())
        try XCTUnwrap(input.requests.last)(true)
        await settle()
        let report = try XCTUnwrap(input.sessions.last)
        XCTAssertEqual(button.display, .starting)
        report(.samples(recording: true, level: 0.3))
        await settle()
        XCTAssertEqual(button.display, .on)
        XCTAssertEqual(button.accessibilityLabel(), "Spoken Notes, Microphone On")
        host.rootView = NotebookWindow(panel: panel, enabled: false)
        host.layoutSubtreeIfNeeded()
        await settle()
        XCTAssertFalse(panel.isVisible)
        _ = button.accessibilityPerformPress()
        XCTAssertEqual(model.capture, .on)
        host.rootView = NotebookWindow(panel: panel, enabled: true)
        host.layoutSubtreeIfNeeded()
        await settle()
        NotificationCenter.default.post(name: NSWindow.didMiniaturizeNotification, object: window)
        XCTAssertTrue(panel.isVisible)
        XCTAssertTrue(button.accessibilityPerformPress())
        await settle()
        XCTAssertEqual(input.pauses, 1)
        XCTAssertFalse(button.accessibilityPerformPress())
        report(.stopped(error: nil))
        await settle()
        XCTAssertEqual(button.display, .off)
        XCTAssertTrue(button.accessibilityPerformPress())
        XCTAssertEqual(model.capture, .requesting)
        window.close()
        XCTAssertEqual(input.closes, 1)
        XCTAssertFalse(panel.isVisible)
        try XCTUnwrap(input.requests.last)(true)
        await settle()
        XCTAssertEqual(model.capture, .off)
        XCTAssertEqual(input.sessions.count, 1)
    }

    @MainActor func testOneClickAndDrag() throws {
        _ = NSApplication.shared
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        let model = Controller(mic: input, box: Outbox(directory: folder))
        let panel = MicrophonePanel(model: model, defaults: defaults)
        defer { panel.orderOut(nil) }
        XCTAssertFalse(panel.hidesOnDeactivate || panel.canHide || panel.canBecomeKey || panel.canBecomeMain)
        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
        XCTAssertTrue(panel.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary]))
        let button = try XCTUnwrap(panel.contentView as? MicButton)
        XCTAssertTrue(button.acceptsFirstMouse(for: nil))
        let screen = try XCTUnwrap(NSScreen.screens.first).visibleFrame
        panel.setFrameOrigin(NSPoint(x: screen.midX, y: screen.midY))
        func event(_ type: NSEvent.EventType, _ x: CGFloat = 16) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(with: type, location: NSPoint(x: x, y: 16),
                modifierFlags: [], timestamp: 1, windowNumber: panel.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }
        var taps = [MicDisplay]()
        button.pressed = { taps.append($0) }
        for mode in [MicDisplay.off, .on, .pausing] {
            button.render(mode)
            button.mouseDown(with: try event(.leftMouseDown))
            button.mouseUp(with: try event(.leftMouseUp))
        }
        XCTAssertEqual(taps, [.off, .on])
        button.render(.on)
        button.mouseDown(with: try event(.leftMouseDown))
        button.render(.off)
        button.mouseUp(with: try event(.leftMouseUp))
        XCTAssertEqual(taps.count, 2, "A stale click must never restart the mic")
        let before = panel.frame.origin
        button.mouseDown(with: try event(.leftMouseDown))
        button.mouseDragged(with: try event(.leftMouseDragged, 38))
        button.mouseUp(with: try event(.leftMouseUp))
        XCTAssertEqual(panel.frame.origin.x, before.x + 22)
        XCTAssertEqual(taps.count, 2)
        XCTAssertEqual(defaults.string(forKey: "floatingMicrophoneOrigin"), NSStringFromPoint(panel.frame.origin))
        button.render(.starting)
        button.mouseDown(with: try event(.leftMouseDown))
        button.render(.on)
        button.mouseUp(with: try event(.leftMouseUp))
        XCTAssertEqual(taps, [.off, .on, .on], "The first audio buffer must not swallow a pause")
        XCTAssertTrue(button.accessibilityPerformPress())
        XCTAssertEqual(taps.count, 4)
    }
}
