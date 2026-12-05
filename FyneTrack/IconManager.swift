import SwiftUI
import UIKit

@MainActor
enum IconManager {
    static func apply(mode: IconColorMode, gradient: GradientPreset, colorScheme: ColorScheme) {
        let alternateName: String?
        switch mode {
        case .automatic:
            alternateName = colorScheme == .dark ? "AppIconDark" : "AppIconLight"
        case .light:
            alternateName = "AppIconLight"
        case .dark:
            alternateName = "AppIconDark"
        case .gradient:
            alternateName = gradient.iconName
        }

        guard UIApplication.shared.supportsAlternateIcons else { return }
        UIApplication.shared.setAlternateIconName(alternateName) { error in
            if let error {
                print("FyneTrack icon update failed: \(error.localizedDescription)")
            }
        }
    }
}
