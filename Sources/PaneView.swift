import SwiftUI

struct PaneView: View {
    @ObservedObject var controller: PaneController

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your prompts").font(.system(size: 13, weight: .medium))
                    Text("Beside " + controller.appName).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button { controller.reload() } label: { Image(systemName: "arrow.clockwise") }
                    .help("Read the session again")
                Button { controller.toggleCollapsed() } label: { Image(systemName: "chevron.compact.right") }
                    .help("Collapse to a thin strip")
            }
            .controlSize(.small)
            .padding(12)

            Menu {
                Button("Follow the window title") { controller.change { $0.pinnedSession = nil } }
                Divider()
                ForEach(controller.sessions.prefix(30), id: \.id) { session in
                    Button(session.name) { controller.change { $0.pinnedSession = session.id } }
                }
            } label: {
                Text(menuTitle).lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 9)

            Divider()

            if let saveError = controller.saveError {
                Text(saveError)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
                    .padding(12)
            }

            if controller.prompts.isEmpty {
                Text(controller.message)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(controller.prompts.enumerated()), id: \.offset) { index, prompt in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("PROMPT \(index + 1)").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                                Text(prompt).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.11))
        .preferredColorScheme(.dark)
    }

    private var menuTitle: String {
        let mode = controller.settings.pinnedSession == nil ? "Following title" : "Chosen"
        return controller.session.map { mode + ": " + $0.name } ?? "Choose a session"
    }
}

/// Shown when the pane is collapsed or has no room.
struct RailView: View {
    @ObservedObject var controller: PaneController

    var body: some View {
        Button { if controller.collapsed { controller.toggleCollapsed() } } label: {
            Image(systemName: "chevron.compact.left")
                .frame(width: railSize.width, height: railSize.height)
                .background(.ultraThinMaterial)
        }
        .buttonStyle(.plain)
        .help(controller.collapsed ? "Expand" : "No room for the pane beside this window")
        .preferredColorScheme(.dark)
    }
}
