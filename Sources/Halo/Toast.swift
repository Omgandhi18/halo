import AppKit
import SwiftUI

/// A short message near the bottom of the screen the pointer is on.
@MainActor
enum Toast {
    private static let bottomOffset = 90.0
    private static let shortSeconds = 1.6
    private static let errorSeconds = 4.5
    private static var generation = 0
    private static let panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        return panel
    }()

    static func show(_ message: String, symbol: String = "checkmark.circle.fill") {
        present(message, symbol: symbol, seconds: shortSeconds)
    }

    static func error(_ message: String) {
        present(message, symbol: "exclamationmark.triangle.fill", seconds: errorSeconds)
    }

    private static func present(_ message: String, symbol: String, seconds: Double) {
        let host = NSHostingView(rootView: ToastView(message: message, symbol: symbol))
        let size = host.fittingSize
        panel.contentView = host
        let mouse = NSEvent.mouseLocation
        let frame = (NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main)?.visibleFrame ?? .zero
        panel.setFrame(NSRect(x: frame.midX - size.width / 2, y: frame.minY + bottomOffset, width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
        generation += 1
        let current = generation
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            if current == generation { panel.orderOut(nil) }
        }
    }
}

private struct ToastView: View {
    let message: String
    let symbol: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
            Text(message).lineLimit(5).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: 440)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
        .padding(8)
    }
}
