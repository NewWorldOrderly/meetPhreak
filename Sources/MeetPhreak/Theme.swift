import SwiftUI

/// Yellow and purple, after the 1995 *Hackers* posters.
enum Theme {
    static let ink     = Color(red: 0.08, green: 0.02, blue: 0.19)   // near-black purple
    static let violet  = Color(red: 0.27, green: 0.08, blue: 0.50)
    static let magenta = Color(red: 0.80, green: 0.22, blue: 0.96)
    static let yellow  = Color(red: 1.00, green: 0.89, blue: 0.10)
    static let hot     = Color(red: 1.00, green: 0.18, blue: 0.43)   // recording

    static let background = LinearGradient(colors: [violet, ink], startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct NeonButtonStyle: ButtonStyle {
    var recording = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.title3, design: .monospaced).weight(.bold))
            .foregroundStyle(recording ? Color.white : Theme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 10).fill(recording ? Theme.hot : Theme.yellow))
            .shadow(color: (recording ? Theme.hot : Theme.magenta).opacity(0.7), radius: 10)
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SmallLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.callout, design: .monospaced))
            .foregroundStyle(Theme.yellow)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
