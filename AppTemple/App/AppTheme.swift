import SwiftUI
import UIKit

struct AppTheme {
    var palette = AppPalette()
    var pages: [AppPage: (inout AppPalette) -> Void] = [:]
    var tabBar: AppBarAppearance?

    func palette(for page: AppPage, inheriting base: AppPalette? = nil) -> AppPalette {
        var resolved = base ?? palette
        pages[page]?(&resolved)
        return resolved
    }
}

enum AppPage: Hashable {
    case dashboard, discover, galleryDetail, inbox, conversation, profile, addresses
    case purchases, signIn, registration
    case recordForm, profileForm, avatarForm, phoneForm, emailForm, passwordForm, addressForm
    case voiceRecording, attachmentPreview
    case custom(String)
}

struct AppPalette {
    var accent = Color(uiColor: .systemBlue)
    var background = Color(uiColor: .systemGroupedBackground)
    var surface = Color(uiColor: .secondarySystemGroupedBackground)
    var text = Color(uiColor: .label)
    var secondaryText = Color(uiColor: .secondaryLabel)
    var highlighted = Color.purple
    var supporting = Color.teal
    var warning = Color.orange
    var success = Color.green
    var danger = Color.red
    var onAccent = Color.white
    var headerStart = Color(red: 0.11, green: 0.19, blue: 0.38)
    var headerEnd = Color(red: 0.14, green: 0.34, blue: 0.55)
    var headerText = Color.white
    var navigationBar: AppBarAppearance?

    static func rgb(_ hex: UInt32) -> Color {
        Color(uiColor: uiColor(hex))
    }

    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            uiColor(traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1
        )
    }
}

struct AppBarAppearance {
    let background: Color
    var colorScheme: ColorScheme? = nil
}

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue = AppTheme()
}

private struct AppPaletteKey: EnvironmentKey {
    static let defaultValue = AppPalette()
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }

    var appPalette: AppPalette {
        get { self[AppPaletteKey.self] }
        set { self[AppPaletteKey.self] = newValue }
    }
}

private struct AppPageTheme: ViewModifier {
    @Environment(\.appTheme) private var theme
    @Environment(\.appPalette) private var parentPalette

    let page: AppPage
    let inheritsParent: Bool

    func body(content: Content) -> some View {
        let palette = theme.palette(for: page, inheriting: inheritsParent ? parentPalette : nil)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.background)
            .foregroundStyle(palette.text)
            .tint(palette.accent)
            .environment(\.appPalette, palette)
            .appBarAppearance(palette.navigationBar, for: .navigationBar)
    }
}

private struct AppTabBarTheme: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    let appearance: AppBarAppearance?

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), let appearance {
            let usesFloatingTabBar = horizontalSizeClass == .compact && verticalSizeClass == .regular
            content
                .overlay {
                    if usesFloatingTabBar {
                        // Tint only the inset reserved for the floating bottom bar.
                        GeometryReader { geometry in
                            let inset = geometry.safeAreaInsets.bottom
                            if inset >= 44 {
                                appearance.background
                                    .frame(height: inset)
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                                    .offset(y: inset)
                            }
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .toolbarBackground(appearance.background, for: .tabBar)
                .toolbarBackground(usesFloatingTabBar ? .hidden : .visible, for: .tabBar)
                .toolbarColorScheme(appearance.colorScheme, for: .tabBar)
        } else {
            content.appBarAppearance(appearance, for: .tabBar)
        }
    }
}

extension View {
    func appPageTheme(_ page: AppPage, inheritsParent: Bool = false) -> some View {
        modifier(AppPageTheme(page: page, inheritsParent: inheritsParent))
    }

    @ViewBuilder
    func appBarAppearance(_ appearance: AppBarAppearance?, for placement: ToolbarPlacement) -> some View {
        if let appearance {
            self.toolbarBackground(appearance.background, for: placement)
                .toolbarBackground(.visible, for: placement)
                .toolbarColorScheme(appearance.colorScheme, for: placement)
        } else {
            self
        }
    }

    func appTabBarAppearance(_ appearance: AppBarAppearance?) -> some View {
        modifier(AppTabBarTheme(appearance: appearance))
    }
}
