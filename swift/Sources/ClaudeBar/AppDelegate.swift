import AppKit
import Combine
import ClaudeBarCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let sessionStore = SessionStore()
    private let permissionHandler = PermissionHandler(timeout: 120.0)
    private var approvalVM: ApprovalViewModel?
    private var approvalWindow: ApprovalWindowController?
    private var menuBar: MenuBarController?
    private var socketServer: SocketServer?
    private let usageService = ClaudeUsageService()
    private let terminalJumper = TerminalJumper()
    private var usageTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        // ViewModel must be created before we override onPendingChange,
        // since the VM installs its own handler in init.
        let vm = ApprovalViewModel(handler: permissionHandler)
        approvalVM = vm
        approvalWindow = ApprovalWindowController(viewModel: vm)
        menuBar = MenuBarController(sessionStore: sessionStore)

        chainPendingObserverForMenuBar()
        installHooks()
        startSocketServer()
        startUsagePolling()
    }

    func applicationWillTerminate(_ notification: Notification) {
        Logger.shared.log("app", "applicationWillTerminate fired", level: "error")
        socketServer?.stop()
        usageTimer?.invalidate()
    }

    // Keep the menubar app alive when the approval window is closed.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        Logger.shared.log("app", "shouldTerminateAfterLastWindowClosed -> false")
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Logger.shared.log("app", "applicationShouldTerminate called, cancelling", level: "error")
        return .terminateCancel
    }

    /// The ApprovalViewModel already installed its own handler.onPendingChange
    /// in its init. Wrap that handler so the MenuBar also sees pending counts.
    private func chainPendingObserverForMenuBar() {
        let original = permissionHandler.onPendingChange
        permissionHandler.onPendingChange = { [weak self] pending in
            original?(pending)
            Task { @MainActor in
                self?.menuBar?.setPendingCount(pending.count)
            }
        }
    }

    private func installHooks() {
        do {
            let installer = HookInstaller(
                settingsPath: Paths.claudeSettings,
                hookBinaryPath: Paths.hookBinary.path
            )
            try installer.install()
            Logger.shared.log("hook", "installed hooks to \(Paths.claudeSettings.path)")
        } catch {
            Logger.shared.log("hook", "install failed: \(error)", level: "error")
        }
    }

    private func startSocketServer() {
        let server = SocketServer(socketPath: Paths.socketPath.path)
        server.onEvent = { [weak self] event, respond in
            guard let self else { return }
            Logger.shared.log("socket", "recv event=\(event.hookType) source=\(event.cliSource) session=\(event.sessionId.prefix(8))")
            self.sessionStore.handle(event: event)

            if event.hookType == "PermissionRequest" {
                let tty = event.tty
                Task { @MainActor in
                    self.terminalJumper.jump(toTTY: tty)
                }
                self.permissionHandler.enqueue(event: event) { decision in
                    respond(PermissionResponse(decision: decision))
                }
            } else {
                respond(PermissionResponse(decision: .allow))
            }
        }
        do {
            try server.start()
            Logger.shared.log("socket", "listening on \(Paths.socketPath.path)")
            socketServer = server
        } catch {
            Logger.shared.log("socket", "start failed: \(error)", level: "error")
        }
    }

    private func startUsagePolling() {
        let poll: () -> Void = { [weak self] in
            guard let self else { return }
            let service = self.usageService
            let menuRef = self.menuBar
            Task {
                let usage = try? await service.fetch()
                await MainActor.run { menuRef?.setUsage(usage ?? nil) }
            }
        }
        poll()
        usageTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in poll() }
    }
}
