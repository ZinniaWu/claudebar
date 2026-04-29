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
            return
        }
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 420, height: 220),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            w.title = "Permission Request"
            w.contentView = NSHostingView(rootView: ApprovalView(viewModel: viewModel))
            w.center()
            w.level = .floating
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
