import SwiftUI
import UIKit

/// Visual design tokens for WABrowser.
/// Light-blue primary accent, neutral crisp light/dark surfaces, subtle Private mode accents,
/// zero heavy blur or resource-heavy effects.
public enum WATheme {
    public static let accent = Color("AccentColor")

    public static let primaryBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.055, green: 0.067, blue: 0.086, alpha: 1.0) // #0E1116
            : UIColor.white
    })

    public static let secondarySurface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.110, green: 0.129, blue: 0.161, alpha: 1.0) // #1C2129
            : UIColor(red: 0.949, green: 0.957, blue: 0.969, alpha: 1.0) // #F2F4F7
    })

    public static let cardSurface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.125, green: 0.145, blue: 0.180, alpha: 1.0) // #20252E
            : UIColor.white
    })

    public static let switcherBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.075, green: 0.086, blue: 0.106, alpha: 1.0) // #13161B
            : UIColor(red: 0.945, green: 0.953, blue: 0.965, alpha: 1.0) // #F1F3F6
    })

    public static let hairline = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.10)
            : UIColor(white: 0.0, alpha: 0.08)
    })

    public static let accentSoftFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.302, green: 0.639, blue: 1.000, alpha: 0.16)
            : UIColor(red: 0.169, green: 0.549, blue: 0.933, alpha: 0.12)
    })

    public static let privateAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.451, green: 0.678, blue: 1.000, alpha: 1.0) // #73ADFF
            : UIColor(red: 0.196, green: 0.459, blue: 0.859, alpha: 1.0) // #3275DB
    })

    public static let privateBadgeFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.145, green: 0.196, blue: 0.290, alpha: 1.0)
            : UIColor(red: 0.898, green: 0.937, blue: 0.996, alpha: 1.0)
    })
}
