import SwiftUI
import UIKit

extension Color {
    // Hörbi purple with light, dark and Increase Contrast variants (matches the AccentColor asset).
    static let horbiPurple = Color(uiColor: UIColor { traits in
        let dark = traits.userInterfaceStyle == .dark
        let high = traits.accessibilityContrast == .high
        switch (dark, high) {
        case (false, false): return UIColor(red: 80 / 255, green: 53 / 255, blue: 149 / 255, alpha: 1)
        case (true, false): return UIColor(red: 183 / 255, green: 166 / 255, blue: 255 / 255, alpha: 1)
        case (false, true): return UIColor(red: 58 / 255, green: 36 / 255, blue: 112 / 255, alpha: 1)
        case (true, true): return UIColor(red: 214 / 255, green: 204 / 255, blue: 255 / 255, alpha: 1)
        }
    })
    // Darker fill for prominent buttons so the white label keeps >= 7:1 contrast in dark mode.
    static let horbiButtonFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 91 / 255, green: 67 / 255, blue: 168 / 255, alpha: 1)
            : UIColor(red: 80 / 255, green: 53 / 255, blue: 149 / 255, alpha: 1)
    })
}

struct ProgressBar: View {
    let fraction: Double
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(uiColor: .systemFill))
                Capsule()
                    .fill(Color.horbiPurple)
                    .frame(width: max(0, min(1, fraction)) * geo.size.width)
                    .widgetAccentable()
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue("\(Int((max(0, min(1, fraction)) * 100).rounded())) %")
    }
}
