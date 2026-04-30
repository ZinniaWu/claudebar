import Combine
import SwiftUI
import AppKit

struct ApprovalView: View {
    @ObservedObject var viewModel: ApprovalViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Claude wants to use")
                .font(.headline)
            Text(viewModel.toolName)
                .font(.title2).bold()
            if !viewModel.inputSummary.isEmpty {
                Text(viewModel.inputSummary)
                    .font(.system(.body, design: .monospaced))
                    .padding(8)
                    .background(Color(nsColor: .textBackgroundColor))
                    .cornerRadius(6)
                    .lineLimit(5)
            }
            HStack {
                Button("Deny") { viewModel.deny() }
                    .keyboardShortcut(.escape)
                Spacer()
                Button("Always Allow") { viewModel.always() }
                Button("Allow") { viewModel.allow() }
                    .keyboardShortcut(.return)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

@MainActor
final class ApprovalWindowController {
    private var window: NSWindow?
    private let viewModel: ApprovalViewModel
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: ApprovalViewModel) {
        self.viewModel = viewModel
        viewModel.$current
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
    }

    private func refresh() {
        if viewModel.current == nil {
            window?.close()
            window = nil
            // Ensure we stay as an accessory app so the menubar icon persists.
            NSApp.setActivationPolicy(.accessory)
            return
        }
        // Recreate if nil or if the user closed it manually (isVisible == false).
        if window == nil || window?.isVisible == false {
            window?.close()
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 420, height: 220),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            // CRITICAL: Cocoa's default is to auto-release the window when
            // closed. Combined with our own strong reference, that causes a
            // double-free inside the next autoreleasepool drain, crashing
            // NSApplication.run with EXC_BAD_ACCESS.
            w.isReleasedWhenClosed = false
            w.title = "Permission Request"
            w.contentView = NSHostingView(rootView: ApprovalView(viewModel: viewModel))
            w.center()
            w.level = .floating
            w.hidesOnDeactivate = false
            window = w
        }
        // orderFrontRegardless shows the window without activating the app,
        // which preserves the accessory activation policy and keeps the
        // menubar icon alive.
        window?.orderFrontRegardless()
    }
}
