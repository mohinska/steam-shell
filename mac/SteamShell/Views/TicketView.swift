import SwiftUI

/// The player as a ticket: who, how much and what. It leans towards the pointer on a loose spring,
/// and the picture made of dots turns into the real one while the pointer is over it.
struct TicketView: View {
    private static let tall: CGFloat = 240, stub: CGFloat = 84, edge: CGFloat = 16
    let model: AppModel
    @State private var avatar: CGImage?
    @State private var dots: DotImage?
    @State private var scene: DotImage?
    @State private var width: CGFloat = 800
    /// where the pointer is, from -1 to 1 both ways
    @State private var aim = CGPoint.zero
    @State private var held = false
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.colorScheme) private var scheme

    private var most: Game? { model.games.filter { $0.minutes > 0 }.max { $0.minutes < $1.minutes } }
    private var last: Game? { model.games.filter { $0.lastPlayed != nil }.max { $0.lastPlayed! < $1.lastPlayed! } }

    var body: some View {
        let shape = TicketShape(stub: Self.stub)
        ZStack { // the pointer is followed on the still frame, or the ticket would chase itself
            HStack(spacing: 0) {
                HStack(spacing: 22) {
                    picture
                    facts
                }
                .padding(Self.edge)
                .background(alignment: .trailing) { background }
                stub.frame(width: Self.stub)
            }
            .frame(height: Self.tall)
            .background(Color(nsColor: .controlBackgroundColor))
            .overlay(alignment: .trailing) { perforation }
            .overlay { light }
            .clipShape(shape)
            .overlay { shape.stroke(.separator) }
            .compositingGroup()
            .shadow(color: .black.opacity(held ? 0.24 : 0.16), radius: held ? 22 : 14, y: held ? 14 : 8)
            .rotation3DEffect(.degrees(calm ? 0 : aim.x * 5), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
            .rotation3DEffect(.degrees(calm ? 0 : -aim.y * 6), axis: (x: 1, y: 0, z: 0), perspective: 0.4)
            .animation(.interpolatingSpring(stiffness: 170, damping: 11), value: aim)
            .animation(.easeOut(duration: 0.25), value: held)
        }
        .contentShape(.rect)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onContinuousHover { phase in
            switch phase {
            case .active(let place):
                aim = CGPoint(x: place.x / max(width, 1) * 2 - 1, y: place.y / Self.tall * 2 - 1)
                held = true
            case .ended:
                aim = .zero
                held = false
            }
        }
        .task(id: model.profile?.avatar) {
            avatar = nil
            dots = nil
            guard let url = model.profile?.avatar, let image = await Pictures.shared.first(of: [url]) else { return }
            avatar = image
            dots = Art.dots(from: image, cols: 52, rows: 52)
        }
        .task(id: most?.id) {
            guard let id = most?.id else { return scene = nil }
            scene = model.sample ? .scene(seed: id) : await Art.shared.dots(id)
        }
    }

    /// The whole avatar: it is square, and nothing of it is cut off.
    private var picture: some View {
        ZStack {
            if let dots {
                DotPicture(image: dots)
            } else {
                SpritePicture(seed: 6).background(Look.card)
            }
            if let avatar {
                Image(decorative: avatar, scale: 1).resizable().interpolation(.high).aspectRatio(contentMode: .fit).opacity(held ? 1 : 0)
            }
        }
        .frame(width: Self.tall - 2 * Self.edge, height: Self.tall - 2 * Self.edge)
        .clipShape(.rect(cornerRadius: 4))
        .accessibilityHidden(true)
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    small("Player")
                    Text(model.profile?.name ?? "Your account").font(.system(size: 28, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                }
                Spacer(minLength: 0)
                if !model.sample { edit }
            }
            ViewThatFits(in: .horizontal) { // a narrow window has no room for all three
                numbers(3)
                numbers(2)
                numbers(1)
            }
            .padding(.top, 16)
            Spacer(minLength: 0)
            if let most { fact("Most played", most.name) }
            if let last { fact("Last played", last.name + ", " + Format.played(last.lastPlayed).replacingOccurrences(of: "Played ", with: "")) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// White in both themes; the edge and the shadow lift it off the white paper.
    private var edit: some View {
        Button { model.editProfile() } label: {
            HStack(spacing: 7) {
                Image(systemName: "pencil")
                Text(width > 660 ? "Edit profile" : "Edit")
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background {
                RoundedRectangle(cornerRadius: Look.small).fill(.white).shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                RoundedRectangle(cornerRadius: Look.small).strokeBorder(.black.opacity(0.12))
            }
            .fixedSize()
        }
        .buttonStyle(PressStyle())
    }

    private func numbers(_ count: Int) -> some View {
        let all = [(model.games.count, "games"), (model.games.reduce(0) { $0 + $1.minutes } / 60, "hours"), (model.unlockedInAll, "achievements")]
        return HStack(alignment: .top, spacing: 26) {
            ForEach(all.prefix(count), id: \.1) { value, label in
                VStack(alignment: .leading, spacing: 7) {
                    DotNumber(text: "\(value)", dot: 4.5, label: label)
                    Text(label).font(.system(size: 12)).foregroundStyle(.secondary).accessibilityHidden(true)
                }
            }
        }
        .fixedSize()
    }

    private func fact(_ name: String, _ value: String) -> some View {
        HStack(spacing: 0) {
            small(name).frame(width: 96, alignment: .leading)
            Text(value).fontWeight(.semibold).lineLimit(1)
        }
        .frame(height: 20)
        .accessibilityElement(children: .combine)
    }

    private func small(_ text: String) -> some View {
        Text(text.uppercased()).font(.system(size: 10, design: .monospaced)).tracking(1).foregroundStyle(.secondary).fixedSize()
    }

    /// The most played game, faint where the words are.
    @ViewBuilder private var background: some View {
        if let scene {
            DotPicture(image: scene)
                .opacity(scheme == .dark ? 0.55 : 0.4)
                .mask { LinearGradient(stops: [.init(color: .clear, location: 0.42), .init(color: .black, location: 1)], startPoint: .leading, endPoint: .trailing) }
        }
    }

    private var stub: some View {
        let id = model.profile?.id ?? "0"
        return HStack(spacing: 8) {
            Canvas { context, size in
                for bar in Barcode.bars(id, length: Int(size.height)) {
                    context.fill(Path(CGRect(x: 0, y: CGFloat(bar.start), width: size.width, height: CGFloat(bar.thick))), with: .color(.primary))
                }
            }
            .frame(width: 30)
            small("Steam Shell No. " + id.suffix(4)).rotationEffect(.degrees(-90)).frame(width: 14)
        }
        .padding(.vertical, 24)
        .accessibilityHidden(true)
    }

    private var perforation: some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 16))
            path.addLine(to: CGPoint(x: 0, y: Self.tall - 16))
        }
        .stroke(.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
        .frame(width: Self.stub)
        .accessibilityHidden(true)
    }

    /// Falls on the paper from where the pointer is.
    private var light: some View {
        RadialGradient(colors: [.white.opacity(scheme == .dark ? 0.12 : 0.45), .clear],
                       center: UnitPoint(x: (aim.x + 1) / 2, y: (aim.y + 1) / 2), startRadius: 0, endRadius: 280)
            .opacity(held ? 1 : 0)
            .allowsHitTesting(false)
    }
}

/// Round corners, and a bite above and below where the stub is torn off.
struct TicketShape: Shape {
    let stub: CGFloat
    var corner: CGFloat = 14
    var bite: CGFloat = 9

    func path(in rect: CGRect) -> Path {
        let x = rect.maxX - stub
        var bites = Path()
        for y in [rect.minY, rect.maxY] { bites.addEllipse(in: CGRect(x: x - bite, y: y - bite, width: 2 * bite, height: 2 * bite)) }
        return Path(roundedRect: rect, cornerRadius: corner).subtracting(bites)
    }
}
