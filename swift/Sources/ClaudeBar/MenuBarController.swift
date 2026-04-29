import AppKit
import Combine
import ClaudeBarCore

@MainActor
final class MenuBarController {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let sessionStore: SessionStore
    private var usage: ClaudeUsage?
    private var pendingCount = 0

    init(sessionStore: SessionStore) {
        self.sessionStore = sessionStore
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "CB"
        statusItem.menu = menu
        rebuildMenu()
        sessionStore.onChange = { [weak self] in
            Task { @MainActor in self?.rebuildMenu() }
        }
    }

    func setUsage(_ u: ClaudeUsage?) {
        usage = u
        rebuildMenu()
        updateTitle()
    }

    func setPendingCount(_ count: Int) {
        pendingCount = count
        updateTitle()
    }

    private func updateTitle() {
        if pendingCount > 0 {
            statusItem.button?.title = "CB ●"
        } else if let u = usage {
            statusItem.button?.title = "CB \(u.percent)%"
        } else {
            statusItem.button?.title = "CB"
        }
    }

    private func rebuildMenu() {
        menu.removeAllItems()

        if let u = usage {
            menu.addItem(withTitle: "Claude Max: \(u.usedTokens)/\(u.totalTokens) (\(u.percent)%)", action: nil, keyEquivalent: "")
        } else {
            menu.addItem(withTitle: "Claude Max: N/A", action: nil, keyEquivalent: "")
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "Sessions", action: nil, keyEquivalent: "")
        let sessions = sessionStore.activeSessions
        if sessions.isEmpty {
            let item = menu.addItem(withTitle: "  (none)", action: nil, keyEquivalent: "")
            item.isEnabled = false
        } else {
            for s in sessions {
                let idPrefix = String(s.id.prefix(8))
                menu.addItem(withTitle: "  \(s.source) · \(idPrefix)", action: nil, keyEquivalent: "")
            }
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }
}
