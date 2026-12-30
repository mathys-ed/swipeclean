import SwiftUI

struct SwipeFeedbackEvent: Identifiable, Equatable {
    let id = UUID()
    let action: SwipeActionType
    let isRightSide: Bool
    let sizeText: String
}

struct SwipeBurstOverlay: View {
    let event: SwipeFeedbackEvent
    @State private var animate = false

    private var accentColor: Color {
        event.action == .keep
            ? Color(red: 0.19, green: 0.82, blue: 0.35)
            : Color(red: 1.0, green: 0.27, blue: 0.23)
    }

    private var iconName: String {
        event.action == .keep ? "checkmark" : "trash.fill"
    }

    var body: some View {
        ZStack {
            RadialGradient(
                gradient: Gradient(colors: [
                    accentColor.opacity(animate ? 0.0 : 0.45),
                    accentColor.opacity(0.0)
                ]),
                center: event.isRightSide ? .trailing : .leading,
                startRadius: 10,
                endRadius: animate ? 340 : 120
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            ZStack {
                ForEach(0..<14, id: \.self) { index in
                    let angle = (Double(index) / 14.0) * 2.0 * .pi
                    let distance: CGFloat = animate ? CGFloat(90 + (index % 3) * 32) : 6
                    let dotSize: CGFloat = CGFloat(6 + (index % 3) * 3)

                    Circle()
                        .fill(accentColor)
                        .frame(width: dotSize, height: dotSize)
                        .shadow(color: accentColor.opacity(0.9), radius: 6)
                        .offset(
                            x: cos(angle) * distance + (event.isRightSide ? 35 : -35),
                            y: sin(angle) * distance
                        )
                        .scaleEffect(animate ? 0.15 : 1.1)
                        .opacity(animate ? 0.0 : 1.0)
                }

                Circle()
                    .stroke(accentColor, lineWidth: animate ? 1.5 : 5)
                    .frame(width: animate ? 190 : 48, height: animate ? 190 : 48)
                    .opacity(animate ? 0.0 : 0.85)
                    .offset(x: event.isRightSide ? 35 : -35)

                ZStack {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 76, height: 76)
                        .shadow(color: accentColor.opacity(0.75), radius: 22)

                    Image(systemName: iconName)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)
                }
                .scaleEffect(animate ? 1.25 : 0.55)
                .opacity(animate ? 0.0 : 1.0)
                .offset(x: event.isRightSide ? 35 : -35)

                if event.action == .trash && !event.sizeText.isEmpty {
                    Text("+\(event.sizeText) en corbeille")
                        .font(.caption.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(accentColor, in: Capsule())
                        .shadow(color: accentColor.opacity(0.6), radius: 10)
                        .offset(y: animate ? 155 : 70)
                        .opacity(animate ? 0.0 : 1.0)
                }
            }
            .allowsHitTesting(false)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.58)) {
                animate = true
            }
        }
    }
}
