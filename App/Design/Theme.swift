import SwiftUI
import UIKit

/// Visual language: motorway signs at night. Sign green and reflective white carry the
/// "car display" state; signal amber marks the one thing to act on or what's playing.
enum Theme {
    static let night = Color(red: 0.035, green: 0.055, blue: 0.050)
    static let surface = Color(red: 0.082, green: 0.110, blue: 0.102)
    static let raised = Color(red: 0.133, green: 0.169, blue: 0.157)
    static let sign = Color(red: 0.039, green: 0.361, blue: 0.259)
    static let reflective = Color(red: 0.957, green: 0.969, blue: 0.949)
    static let secondaryText = Color(red: 0.655, green: 0.714, blue: 0.690)
    static let amber = Color(red: 1.000, green: 0.710, blue: 0.180)
    static let alert = Color(red: 1.000, green: 0.478, blue: 0.420)

    static let margin: CGFloat = 20
    static let corner: CGFloat = 12

    static let uiNight = UIColor(red: 0.035, green: 0.055, blue: 0.050, alpha: 1)
    static let uiReflective = UIColor(red: 0.957, green: 0.969, blue: 0.949, alpha: 1)
}

extension Font {
    /// Wide lettering, like a road sign. Titles only.
    static func signage(_ style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .system(style, weight: weight).width(.expanded)
    }
}

/// The logo: a road running to the horizon, turned into a play button.
struct RoadMark: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.addLines([point(0.04, 0.03), point(0.04, 0.97), point(0.98, 0.5)])
        path.closeSubpath()
        for (start, end) in [(0.12, 0.35), (0.43, 0.59), (0.655, 0.765)] as [(CGFloat, CGFloat)] {
            func half(_ x: CGFloat) -> CGFloat { (0.98 - x) * 0.09 }
            path.addLines([point(start, 0.5 - half(start)), point(end, 0.5 - half(end)),
                           point(end, 0.5 + half(end)), point(start, 0.5 + half(start))])
            path.closeSubpath()
        }
        return path
    }
}

struct RoadMarkView: View {
    var color: Color = Theme.reflective
    var size: CGFloat = 40

    var body: some View {
        RoadMark()
            .fill(color, style: FillStyle(eoFill: true))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Amber: the main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.night)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.amber, in: RoundedRectangle(cornerRadius: Theme.corner))
            .opacity(isEnabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.reflective)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: Theme.corner))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Pressed feedback for artwork tiles and rows.
struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}

extension View {
    /// Night background for lists and forms.
    func themedList() -> some View {
        scrollContentBackground(.hidden).background(Theme.night)
    }

    func themedRow() -> some View {
        listRowBackground(Theme.surface)
    }
}
