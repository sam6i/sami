import SwiftUI

struct Ball: Identifiable {
    let id: Int
    var position: CGPoint
    var velocity = CGVector.zero
    let isCue: Bool
    var pocketed = false

    var color: Color {
        switch id {
        case 0: return .white
        case 1: return .yellow
        case 2: return .blue
        case 3: return .red
        case 4: return .purple
        case 5: return .orange
        case 6: return .green
        default: return .black
        }
    }
}

struct ContentView: View {
    @State private var balls: [Ball] = []
    @State private var shots = 0
    @State private var message = "اسحب من الكرة البيضاء واتركها لتسدد"
    @State private var dragStart: CGPoint?
    @State private var dragCurrent: CGPoint?
    @State private var tableSize: CGSize = .zero

    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private var ballRadius: CGFloat {
        max(11, min(tableSize.width, tableSize.height) * 0.032)
    }

    private var pocketRadius: CGFloat { ballRadius * 1.55 }

    private var isMoving: Bool {
        balls.contains { !$0.pocketed && hypot($0.velocity.dx, $0.velocity.dy) > 4 }
    }

    private var pocketedCount: Int {
        balls.filter { !$0.isCue && $0.pocketed }.count
    }

    private var totalBalls: Int {
        balls.filter { !$0.isCue }.count
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading) {
                    Text("بلياردو سامي")
                        .font(.title2.bold())
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text("🎱 \(pocketedCount)/\(totalBalls)")
                        .font(.headline)
                    Text("التسديدات: \(shots)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)

            GeometryReader { geometry in
                ZStack {
                    RoundedRectangle(cornerRadius: 28)
                        .fill(Color(red: 0.45, green: 0.25, blue: 0.12))
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color(red: 0.05, green: 0.45, blue: 0.25))
                        .padding(14)

                    ForEach(Array(pockets(in: geometry.size).enumerated()), id: \.offset) { _, pocket in
                        Circle()
                            .fill(.black)
                            .frame(width: pocketRadius * 2, height: pocketRadius * 2)
                            .position(pocket)
                    }

                    if let cue = balls.first(where: { $0.isCue && !$0.pocketed }),
                       let current = dragCurrent, !isMoving {
                        Path { path in
                            path.move(to: cue.position)
                            path.addLine(to: current)
                        }
                        .stroke(.white.opacity(0.85),
                                style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                    }

                    ForEach(balls.filter { !$0.pocketed }) { ball in
                        ZStack {
                            Circle()
                                .fill(ball.color)
                                .shadow(radius: 3, y: 2)
                            if !ball.isCue {
                                Circle()
                                    .fill(.white)
                                    .frame(width: ballRadius * 1.05, height: ballRadius * 1.05)
                                Text("\(ball.id)")
                                    .font(.system(size: ballRadius * 0.85, weight: .bold))
                                    .foregroundStyle(.black)
                            }
                        }
                        .frame(width: ballRadius * 2, height: ballRadius * 2)
                        .position(ball.position)
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { value in
                            guard !isMoving else { return }
                            if dragStart == nil { dragStart = value.startLocation }
                            dragCurrent = value.location
                        }
                        .onEnded { value in
                            defer {
                                dragStart = nil
                                dragCurrent = nil
                            }
                            guard !isMoving,
                                  let cueIndex = balls.firstIndex(where: { $0.isCue && !$0.pocketed })
                            else { return }
                            let dx = value.location.x - balls[cueIndex].position.x
                            let dy = value.location.y - balls[cueIndex].position.y
                            let distance = hypot(dx, dy)
                            guard distance > 18 else { return }
                            let power = min(distance, 240) * 4.2
                            balls[cueIndex].velocity = CGVector(
                                dx: dx / distance * power,
                                dy: dy / distance * power
                            )
                            shots += 1
                            message = "تسديدة \(shots)…"
                        }
                )
                .onAppear {
                    tableSize = geometry.size
                    if balls.isEmpty { setup(size: geometry.size) }
                }
                .onChange(of: geometry.size) { _, newSize in
                    tableSize = newSize
                }
            }
            .padding(.horizontal, 10)

            Button {
                setup(size: tableSize)
                shots = 0
                message = "لعبة جديدة، اسحب من الكرة البيضاء واتركها لتسدد"
            } label: {
                Label("لعبة جديدة", systemImage: "arrow.counterclockwise")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .onReceive(timer) { _ in
            stepPhysics()
        }
    }

    private func pockets(in size: CGSize) -> [CGPoint] {
        let inset: CGFloat = 18
        return [
            CGPoint(x: inset, y: inset),
            CGPoint(x: size.width / 2, y: inset - 4),
            CGPoint(x: size.width - inset, y: inset),
            CGPoint(x: inset, y: size.height - inset),
            CGPoint(x: size.width / 2, y: size.height - inset + 4),
            CGPoint(x: size.width - inset, y: size.height - inset)
        ]
    }

    private func setup(size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let r = max(11, min(size.width, size.height) * 0.032)
        var newBalls = [Ball(id: 0,
                             position: CGPoint(x: size.width / 2, y: size.height * 0.74),
                             isCue: true)]
        let apex = CGPoint(x: size.width / 2, y: size.height * 0.30)
        var nextID = 1
        for row in 0..<3 {
            for column in 0...row {
                let x = apex.x + CGFloat(column) * r * 2.08 - CGFloat(row) * r * 1.04
                let y = apex.y - CGFloat(row) * r * 1.86
                newBalls.append(Ball(id: nextID,
                                     position: CGPoint(x: x, y: y),
                                     isCue: false))
                nextID += 1
            }
        }
        newBalls.append(Ball(id: 7,
                             position: CGPoint(x: size.width / 2, y: size.height * 0.14),
                             isCue: false))
        balls = newBalls
    }

    private func stepPhysics() {
        guard tableSize.width > 0, isMoving else { return }
        let dt: CGFloat = 1.0 / 60.0
        let r = ballRadius
        let minX = 14 + r
        let maxX = tableSize.width - 14 - r
        let minY = 14 + r
        let maxY = tableSize.height - 14 - r
        let pocketList = pockets(in: tableSize)

        for index in balls.indices where !balls[index].pocketed {
            balls[index].position.x += balls[index].velocity.dx * dt
            balls[index].position.y += balls[index].velocity.dy * dt
            balls[index].velocity.dx *= 0.986
            balls[index].velocity.dy *= 0.986
            if hypot(balls[index].velocity.dx, balls[index].velocity.dy) < 5 {
                balls[index].velocity = .zero
            }

            if balls[index].position.x < minX {
                balls[index].position.x = minX
                balls[index].velocity.dx = abs(balls[index].velocity.dx) * 0.86
            } else if balls[index].position.x > maxX {
                balls[index].position.x = maxX
                balls[index].velocity.dx = -abs(balls[index].velocity.dx) * 0.86
            }
            if balls[index].position.y < minY {
                balls[index].position.y = minY
                balls[index].velocity.dy = abs(balls[index].velocity.dy) * 0.86
            } else if balls[index].position.y > maxY {
                balls[index].position.y = maxY
                balls[index].velocity.dy = -abs(balls[index].velocity.dy) * 0.86
            }

            for pocket in pocketList {
                let distance = hypot(balls[index].position.x - pocket.x,
                                     balls[index].position.y - pocket.y)
                if distance < pocketRadius {
                    if balls[index].isCue {
                        balls[index].position = CGPoint(x: tableSize.width / 2,
                                                        y: tableSize.height * 0.74)
                        balls[index].velocity = .zero
                        message = "دخلت الكرة البيضاء! رجعتها لك، كمّل"
                    } else {
                        balls[index].pocketed = true
                        balls[index].velocity = .zero
                        message = pocketedCount + 1 >= totalBalls
                            ? "مبروك! خلّصت كل الكرات في \(shots) تسديدة 🏆"
                            : "أحسنت! دخلت كرة 🎱"
                    }
                    break
                }
            }
        }

        for i in balls.indices where !balls[i].pocketed {
            for j in balls.indices where j > i && !balls[j].pocketed {
                let dx = balls[j].position.x - balls[i].position.x
                let dy = balls[j].position.y - balls[i].position.y
                let distance = hypot(dx, dy)
                let minimum = r * 2
                guard distance > 0, distance < minimum else { continue }

                let nx = dx / distance
                let ny = dy / distance
                let overlap = (minimum - distance) / 2
                balls[i].position.x -= nx * overlap
                balls[i].position.y -= ny * overlap
                balls[j].position.x += nx * overlap
                balls[j].position.y += ny * overlap

                let relative = (balls[i].velocity.dx - balls[j].velocity.dx) * nx
                    + (balls[i].velocity.dy - balls[j].velocity.dy) * ny
                guard relative > 0 else { continue }
                let impulse = relative * 0.96
                balls[i].velocity.dx -= impulse * nx
                balls[i].velocity.dy -= impulse * ny
                balls[j].velocity.dx += impulse * nx
                balls[j].velocity.dy += impulse * ny
            }
        }
    }
}
