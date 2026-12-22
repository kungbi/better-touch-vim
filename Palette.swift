import SwiftUI

extension Color {
    init(rgb:Int) {
        self.init(.sRGB,red:Double(rgb>>16 & 255)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255,opacity:1)
    }
}

extension EditorTheme {
    var name: String {
        switch self {
        case .dracula: return "Dracula"
        case .vim: return "Vim"
        case .mint: return "Mint"
        case .iris: return "Iris"
        case .amber: return "Amber"
        }
    }
    var accent: Color {
        switch self {
        case .dracula: return Color(rgb:0xBD93F9)
        case .vim: return Color(rgb:0xA1DD97)
        case .mint: return Color(rgb:0x72DED1)
        case .iris: return Color(rgb:0xC4A7FF)
        case .amber: return Color(rgb:0xFFBF79)
        }
    }
}

// Dracula base and syntax colors follow https://draculatheme.com/spec.
// Use a lighter secondary text tone than Comment for small Korean labels.
struct Ink {
    let theme:EditorTheme
    var accent:Color {theme.accent}
    var dracula:Bool {theme == .dracula}
    var bg:Color {Color(rgb:dracula ? 0x282A36:0x191B22)}
    var surface:Color {Color(rgb:dracula ? 0x21222C:0x1F222A)}
    var raised:Color {Color(rgb:dracula ? 0x343746:0x2A2E39)}
    var line:Color {Color(rgb:dracula ? 0x414357:0x363B48)}
    var selection:Color {dracula ? Color(rgb:0x44475A):line}
    var text:Color {Color(rgb:dracula ? 0xF8F8F2:0xF0F2F7)}
    var muted:Color {Color(rgb:dracula ? 0xB6BDD8:0xABB2C3)}
    var blue:Color {Color(rgb:dracula ? 0x8BE9FD:0x90BDF9)}
    var orange:Color {Color(rgb:dracula ? 0xFFB86C:0xFFC784)}
    var lilac:Color {Color(rgb:dracula ? 0xBD93F9:0xC1ABFF)}
    var pink:Color {Color(rgb:dracula ? 0xFF79C6:0xFF998E)}
    var red:Color {Color(rgb:dracula ? 0xFF5555:0xFF675D)}
    var yellow:Color {Color(rgb:dracula ? 0xF1FA8C:0xFFE6C4)}
    var success:Color {dracula ? Color(rgb:0x50FA7B):accent}
    var grid:Color {dracula ? Color(rgb:0x6272A4).opacity(0.64):line}
    var header:Color {Color(rgb:dracula ? 0x413957:0x303443)}
    var devices:[Color] {dracula ? [Color(rgb:0x555775),Color(rgb:0x292A3C)]:[Color(rgb:0x484F60),Color(rgb:0x202532)]}

    init(_ id:Int) {theme=EditorTheme(rawValue:id) ?? .dracula}
}

private struct InkKey:EnvironmentKey {
    static let defaultValue=Ink(EditorTheme.dracula.rawValue)
}
extension EnvironmentValues {
    var ink:Ink {
        get {self[InkKey.self]}
        set {self[InkKey.self]=newValue}
    }
}
