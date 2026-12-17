import SwiftUI

extension Color {
    static let horbiPurple = Color(red: 80 / 255, green: 53 / 255, blue: 149 / 255)
}

struct ProgressBar: View {
    let fraction: Double
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(red: 0.78, green: 0.78, blue: 0.84))
                Capsule()
                    .fill(Color.horbiPurple)
                    .frame(width: max(0, min(1, fraction)) * geo.size.width)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue("\(Int((max(0, min(1, fraction)) * 100).rounded())) %")
    }
}
