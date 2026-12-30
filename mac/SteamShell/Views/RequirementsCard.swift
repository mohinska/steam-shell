import SwiftUI

/// What the game needs, one system at a time; macOS first when the game runs on it.
/// A click on the title folds it, and it stays so for all games.
struct RequirementsCard: View {
    let requirements: Requirements
    @State private var chosen: String?
    @AppStorage("requirementsFolded") private var folded = false

    var body: some View {
        if let system = requirements.systems.first(where: { $0.name == chosen }) ?? requirements.systems.first {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 6) {
                    Button { folded.toggle() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                                .rotationEffect(.degrees(folded ? -90 : 0))
                            Text("System requirements").font(.system(size: 16, weight: .bold))
                            Spacer(minLength: 0)
                        }
                        .frame(height: 30)
                        .contentShape(.rect)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("System requirements, \(folded ? "folded" : "open")")
                    if !folded { ForEach(requirements.systems, id: \.name) { item in
                        let on = item.name == system.name
                        Button { chosen = item.name } label: {
                            SystemIcon(name: item.name)
                                .foregroundStyle(on ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                                .frame(width: 40, height: 30)
                                .background(on ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: .rect(cornerRadius: Look.small))
                        }
                        .buttonStyle(PressStyle())
                        .help(item.name)
                        .accessibilityLabel(item.name)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    } }
                }
                if !folded {
                    HStack(alignment: .top, spacing: 32) {
                        if !system.minimum.isEmpty { column("Minimum", system.minimum) }
                        if !system.recommended.isEmpty { column("Recommended", system.recommended) }
                    }
                    .transition(.opacity)
                }
            }
            .card()
            .springy(chosen)
            .springy(folded)
        }
    }

    private func column(_ title: String, _ lines: [Requirements.Line]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).fontWeight(.semibold)
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                VStack(alignment: .leading, spacing: 2) {
                    if !line.name.isEmpty { Text(line.name).font(.system(size: 12)).foregroundStyle(.secondary) }
                    Text(line.value).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
