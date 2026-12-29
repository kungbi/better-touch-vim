import AppKit

enum Surface: Int, CaseIterable, Identifiable {
    case pad, mouse
    var id: Int { rawValue }
    var title: String { self == .pad ? "트랙패드" : "매직 마우스" }
    var icon: String { self == .pad ? "rectangle" : "computermouse" }
    var file: String { self == .pad ? "trackpad" : "magic_mouse" }
    var gestures: [GestureID] {
        self == .pad ? Self.padGestures : Self.mouseGestures
    }
    private static let padGestures = catalog(for: .pad)
    private static let mouseGestures = catalog(for: .mouse)

    // Keep the same order in the sidebar, the add menu, search and keyboard navigation.
    private static func catalog(for device: Surface) -> [GestureID] {
        (1...5).flatMap { count -> [GestureID] in
            var motions: [Motion] = [.click]
            if device == .pad { motions.append(.forceClick) }
            motions += [.tap, .hold]
            var gestures = motions.map { GestureID(count, $0) }
            for motion in [Motion.click, .tap] {
                gestures += Corner.allCases.map { GestureID(count, motion, corner: $0) }
            }
            motions = [.left, .right, .up, .down, .upLeft, .upRight, .downLeft, .downRight]
            if device == .pad && count >= 2 {
                motions += [.pinch, .spread]
                if count == 2 { motions += [.clockwise, .counterclockwise] }
            }
            if count == 2 { motions += [.tipLeft, .tipRight] }
            return gestures + motions.map { GestureID(count, $0) }
        }
    }
}

struct FingerGroup: Identifiable {
    let count: Int
    let gestures: [GestureID]
    var id: Int { count }
    var title: String { "\(count)손가락" }

    static func grouped(_ gestures: [GestureID]) -> [FingerGroup] {
        let groups = Dictionary(grouping: gestures, by: \.count)
        return groups.map { FingerGroup(count: $0.key, gestures: $0.value) }.sorted { $0.count < $1.count }
    }

    func startsNewFamily(_ gesture: GestureID) -> Bool {
        guard let index = gestures.firstIndex(of: gesture), index > 0 else { return false }
        let previous = gestures[index - 1]
        if previous.corner != nil || gesture.corner != nil {
            return previous.motion != gesture.motion || previous.corner == nil || gesture.corner == nil
        }
        return previous.motion.family != gesture.motion.family
    }
}

// Multitouch coordinates are normalized, with the origin at the bottom left.
enum Corner: String, CaseIterable {
    case topLeft, topRight, bottomLeft, bottomRight
    static let fraction = 0.25
    var left: Bool { self == .topLeft || self == .bottomLeft }
    var top: Bool { self == .topLeft || self == .topRight }
    var label: String { (left ? "왼쪽" : "오른쪽") + (top ? " 위" : " 아래") }
    var shortName: String { (left ? "좌" : "우") + (top ? "상단" : "하단") }
    var icon: String {
        "arrow." + (top ? "up" : "down") + (left ? ".left" : ".right") + ".square"
    }
    static func at(_ points: [Point]) -> Corner? {
        guard !points.isEmpty else { return nil }
        let x = points.reduce(0.0) { $0 + $1.x } / Double(points.count)
        let y = points.reduce(0.0) { $0 + $1.y } / Double(points.count)
        guard (x <= fraction || x >= 1 - fraction), (y <= fraction || y >= 1 - fraction) else { return nil }
        if y >= 1 - fraction { return x <= fraction ? .topLeft : .topRight }
        return x <= fraction ? .bottomLeft : .bottomRight
    }
}

enum Motion: String, Codable {
    case tap, click, forceClick, left, right, up, down, tipLeft, tipRight
    case hold, upLeft, upRight, downLeft, downRight, pinch, spread, clockwise, counterclockwise
    enum Family { case press, swipe, diagonal, scale, rotation, tipTap }
    var family: Family {
        switch self {
        case .tap, .click, .forceClick, .hold: return .press
        case .left, .right, .up, .down: return .swipe
        case .upLeft, .upRight, .downLeft, .downRight: return .diagonal
        case .pinch, .spread: return .scale
        case .clockwise, .counterclockwise: return .rotation
        case .tipLeft, .tipRight: return .tipTap
        }
    }
    var label: String {
        switch self {
        case .left: return "왼쪽 쓸기"
        case .right: return "오른쪽 쓸기"
        case .up: return "위로 쓸기"
        case .down: return "아래로 쓸기"
        case .upLeft: return "왼쪽 위로 쓸기"
        case .upRight: return "오른쪽 위로 쓸기"
        case .downLeft: return "왼쪽 아래로 쓸기"
        case .downRight: return "오른쪽 아래로 쓸기"
        case .hold: return "길게 터치"
        case .pinch: return "모으기"
        case .spread: return "벌리기"
        case .clockwise: return "시계 방향 회전"
        case .counterclockwise: return "반시계 방향 회전"
        case .tap: return "탭"
        case .click: return "클릭"
        case .forceClick: return "포스 클릭"
        case .tipLeft: return "왼쪽 팁탭"
        case .tipRight: return "오른쪽 팁탭"
        }
    }
    var icon: String {
        switch self {
        case .tap: return "hand.tap"
        case .click: return "cursorarrow.click"
        case .forceClick: return "circle.circle.fill"
        case .left: return "arrow.left"
        case .right: return "arrow.right"
        case .up: return "arrow.up"
        case .down: return "arrow.down"
        case .upLeft: return "arrow.up.left"
        case .upRight: return "arrow.up.right"
        case .downLeft: return "arrow.down.left"
        case .downRight: return "arrow.down.right"
        case .hold: return "timer"
        case .pinch: return "minus.magnifyingglass"
        case .spread: return "plus.magnifyingglass"
        case .clockwise: return "arrow.clockwise"
        case .counterclockwise: return "arrow.counterclockwise"
        case .tipLeft: return "arrow.left.to.line"
        case .tipRight: return "arrow.right.to.line"
        }
    }
    var keywords: String {
        switch self {
        case .hold: return "길게누르기 롱탭 longpress"
        case .pinch: return "핀치 핀치인 축소"
        case .spread: return "핀치 핀치아웃 확대"
        case .clockwise, .counterclockwise: return "회전 돌리기 rotate"
        case .forceClick: return "forceclick 세게클릭 강하게클릭"
        case .upLeft, .upRight, .downLeft, .downRight: return "대각선쓸기 diagonal"
        default: return ""
        }
    }
}
struct GestureID: Hashable, Identifiable {
    let count: Int
    let motion: Motion
    let corner: Corner?
    init(_ n:Int, _ m: Motion, corner: Corner? = nil) {count=n; motion=m; self.corner=corner}
    var id: String { "\(count).\(motion.rawValue)" + (corner.map { "." + $0.rawValue } ?? "") }
    var tip: Bool { motion == .tipLeft || motion == .tipRight }
    var label: String { (corner.map { $0.label + " 코너 " } ?? "") + motion.label }
    var icon: String { corner?.icon ?? motion.icon }
    var title: String { tip ? label : "\(count)손가락 " + label }
    var defaultsToOption: Bool { count == 1 && corner == nil && motion != .forceClick }
    func resolvingCorner(at points: [Point], enabled: (GestureID) -> Bool) -> GestureID {
        guard let corner = Corner.at(points) else { return self }
        let specific = GestureID(count, motion, corner: corner)
        return enabled(specific) ? specific : self
    }
    var hint: String {
        if let corner {
            let position = count == 1 ? "손가락을" : "손가락 \(count)개의 중심을"
            let action = motion == .click ? "한 번 클릭하세요." : "누르지 말고 가볍게 댔다 떼세요."
            return "기기 표면의 \(corner.label) 모서리에 \(position) 맞추고 \(action)"
        }
        if motion == .forceClick {
            return "손가락 \(count)개로 트랙패드를 클릭하고, 두 번째 딸깍이 느껴질 때까지 조금 더 눌렀다가 놓으세요."
        }
        if motion == .click {return "손가락 \(count)개를 가만히 올린 채 한 번 클릭하고 바로 놓으세요."}
        if tip { return "한 손가락을 올리고 옆을 다른 손가락으로 톡 두드린 뒤 두 손가락을 떼세요." }
        if motion == .tap { return "누르지 말고 손가락 \(count)개를 동시에 가볍게 댔다 떼세요." }
        if motion == .hold { return "클릭하지 말고 손가락 \(count)개를 동시에 올려 0.5~1초 동안 가만히 두었다가 함께 떼세요. 뗄 때 실행돼요." }
        if motion == .pinch { return "손가락 \(count)개를 넓게 펼쳐 대고 중심을 향해 모으세요." }
        if motion == .spread { return "손가락 \(count)개를 가까이 대고 바깥쪽으로 벌리세요." }
        if motion.family == .rotation {
            return "두 손가락의 간격을 유지하고 가운데를 중심으로 \(motion == .clockwise ? "시계" : "반시계") 방향으로 30° 정도 돌리세요."
        }
        let direction = motion.label.replacingOccurrences(of:" 쓸기",with:"")
        return "손가락 \(count)개로 \(direction) 쓸어 보세요."
    }
}
enum Command: String, Codable, CaseIterable, Identifiable {
    case none, left, right, top, bottom, maximize, restore, center, minimize, previous, desktop, expose, cycle, shortcut, closeHovered, closeFocused, minimizeHovered
    case topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
    case previousDisplay, nextDisplay, fullScreen, spaceLeft, spaceRight, hideApp
    case previousTab, nextTab, newTab, reopenTab, goBack, goForward, reload, addressBar
    case copy, paste, cut, selectAll, undo, redo, find, save
    case spotlight, captureRegion, captureTools, emoji
    var id:String {rawValue}
    var targetsPointer: Bool { self == .minimizeHovered || self == .closeHovered }

    private struct Definition {
        let name: String
        let icon: String
        let detail: String
        var key: (UInt16, CGEventFlags)? = nil
    }

    var name: String { definition.name }
    var icon: String { definition.icon }
    var detail: String { definition.detail }
    var preset: (UInt16, CGEventFlags)? { definition.key }

    private var definition: Definition {
        switch self {
        case .closeHovered:
            return Definition(name:"커서 아래 창 닫기", icon:"cursorarrow.click", detail:"일반 창이나 Mission Control 미리보기 위에서 닫아요.")
        case .closeFocused:
            return Definition(name:"활성 창 닫기", icon:"xmark.circle", detail:"현재 활성 창의 닫기 버튼을 눌러요.")
        case .none:
            return Definition(name:"할당 안 함", icon:"minus", detail:"아래에서 동작을 선택하거나 단축키를 지정하세요.")
        case .left:
            return Definition(name:"왼쪽 절반", icon:"rectangle.lefthalf.filled", detail:"활성 창을 화면 왼쪽 절반에 맞춰요.")
        case .right:
            return Definition(name:"오른쪽 절반", icon:"rectangle.righthalf.filled", detail:"활성 창을 화면 오른쪽 절반에 맞춰요.")
        case .top:
            return Definition(name:"위쪽 절반", icon:"rectangle.tophalf.filled", detail:"화면 위쪽 절반을 채워요.")
        case .bottom:
            return Definition(name:"아래쪽 절반", icon:"rectangle.bottomhalf.filled", detail:"화면 아래쪽 절반을 채워요.")
        case .maximize:
            return Definition(name:"창 최대화", icon:"arrow.up.left.and.arrow.down.right", detail:"메뉴 막대와 Dock을 제외한 영역을 채워요.")
        case .restore:
            return Definition(name:"크기 복원", icon:"arrow.uturn.backward", detail:"배치하기 전의 위치와 크기로 돌려요.")
        case .center:
            return Definition(name:"가운데 배치", icon:"viewfinder", detail:"창을 현재 화면 가운데로 옮겨요.")
        case .minimize:
            return Definition(name:"활성 창 최소화", icon:"minus.circle", detail:"활성 창을 Dock으로 내려요.")
        case .minimizeHovered:
            return Definition(name:"커서 아래 창 최소화", icon:"cursorarrow", detail:"포인터가 가리키는 창만 Dock으로 내려요. Mission Control에서도 쓸 수 있어요.")
        case .previous:
            return Definition(name:"직전 앱 전환", icon:"arrow.left.arrow.right", detail:"마지막으로 사용한 앱으로 전환해요.")
        case .desktop:
            return Definition(name:"Mission Control", icon:"rectangle.3.group", detail:"Mission Control에서 열려 있는 창을 봐요.")
        case .expose:
            return Definition(name:"앱 윈도우 보기", icon:"square.stack", detail:"사용 중인 앱의 창을 모아 봐요.")
        case .cycle:
            return Definition(name:"다음 창 전환", icon:"macwindow.on.rectangle", detail:"같은 앱에서 다음 창으로 전환해요.")
        case .shortcut:
            return Definition(name:"사용자 단축키", icon:"keyboard", detail:"현재 사용 중인 앱에 키 조합을 보내요.")
        case .topLeft:
            return Definition(name:"왼쪽 위", icon:"arrow.up.left", detail:"활성 창을 화면 왼쪽 위 ¼에 맞춰요.")
        case .topRight:
            return Definition(name:"오른쪽 위", icon:"arrow.up.right", detail:"활성 창을 화면 오른쪽 위 ¼에 맞춰요.")
        case .bottomLeft:
            return Definition(name:"왼쪽 아래", icon:"arrow.down.left", detail:"활성 창을 화면 왼쪽 아래 ¼에 맞춰요.")
        case .bottomRight:
            return Definition(name:"오른쪽 아래", icon:"arrow.down.right", detail:"활성 창을 화면 오른쪽 아래 ¼에 맞춰요.")
        case .leftThird:
            return Definition(name:"왼쪽 ⅓", icon:"rectangle.split.3x1", detail:"화면을 세로로 나눠 왼쪽 한 칸을 채워요.")
        case .centerThird:
            return Definition(name:"가운데 ⅓", icon:"rectangle.split.3x1", detail:"화면을 세로로 나눠 가운데 한 칸을 채워요.")
        case .rightThird:
            return Definition(name:"오른쪽 ⅓", icon:"rectangle.split.3x1", detail:"화면을 세로로 나눠 오른쪽 한 칸을 채워요.")
        case .leftTwoThirds:
            return Definition(name:"왼쪽 ⅔", icon:"rectangle.lefthalf.filled", detail:"화면을 세로로 나눠 왼쪽 두 칸을 채워요.")
        case .rightTwoThirds:
            return Definition(name:"오른쪽 ⅔", icon:"rectangle.righthalf.filled", detail:"화면을 세로로 나눠 오른쪽 두 칸을 채워요.")
        case .previousDisplay:
            return Definition(name:"이전 모니터", icon:"display", detail:"화면 배치 순서에서 이전 모니터로 창을 옮겨요.")
        case .nextDisplay:
            return Definition(name:"다음 모니터", icon:"display", detail:"화면 배치 순서에서 다음 모니터로 창을 옮겨요.")
        case .fullScreen:
            return Definition(name:"전체 화면", icon:"arrow.up.left.and.arrow.down.right.circle", detail:"⌃⌘F · 전체 화면을 켜거나 꺼요.", key:(3, [.maskControl, .maskCommand]))
        case .spaceLeft:
            return Definition(name:"왼쪽 공간", icon:"arrow.left.square", detail:"⌃← · 왼쪽 데스크탑으로 이동해요.", key:(123, [.maskControl, .maskSecondaryFn]))
        case .spaceRight:
            return Definition(name:"오른쪽 공간", icon:"arrow.right.square", detail:"⌃→ · 오른쪽 데스크탑으로 이동해요.", key:(124, [.maskControl, .maskSecondaryFn]))
        case .hideApp:
            return Definition(name:"앱 가리기", icon:"eye.slash", detail:"⌘H · 현재 앱의 모든 창을 가려요.", key:(4, [.maskCommand]))
        case .previousTab:
            return Definition(name:"이전 탭", icon:"chevron.left.square", detail:"⌃⇧Tab · 이전 탭으로 이동해요.", key:(48, [.maskControl, .maskShift]))
        case .nextTab:
            return Definition(name:"다음 탭", icon:"chevron.right.square", detail:"⌃Tab · 다음 탭으로 이동해요.", key:(48, [.maskControl]))
        case .newTab:
            return Definition(name:"새 탭", icon:"plus.square", detail:"⌘T · 새 탭을 열어요.", key:(17, [.maskCommand]))
        case .reopenTab:
            return Definition(name:"닫은 탭 복원", icon:"arrow.uturn.backward.square", detail:"⇧⌘T · 마지막에 닫은 탭을 다시 열어요.", key:(17, [.maskCommand, .maskShift]))
        case .goBack:
            return Definition(name:"뒤로", icon:"chevron.left", detail:"⌘[ · 이전 페이지로 이동해요.", key:(33, [.maskCommand]))
        case .goForward:
            return Definition(name:"앞으로", icon:"chevron.right", detail:"⌘] · 다음 페이지로 이동해요.", key:(30, [.maskCommand]))
        case .reload:
            return Definition(name:"새로고침", icon:"arrow.clockwise", detail:"⌘R · 현재 페이지를 다시 불러와요.", key:(15, [.maskCommand]))
        case .addressBar:
            return Definition(name:"주소창", icon:"link", detail:"⌘L · 주소창을 선택해요.", key:(37, [.maskCommand]))
        case .copy:
            return Definition(name:"복사", icon:"doc.on.doc", detail:"⌘C · 선택한 내용을 복사해요.", key:(8, [.maskCommand]))
        case .paste:
            return Definition(name:"붙여넣기", icon:"doc.on.clipboard", detail:"⌘V · 클립보드 내용을 붙여 넣어요.", key:(9, [.maskCommand]))
        case .cut:
            return Definition(name:"잘라내기", icon:"scissors", detail:"⌘X · 선택한 내용을 잘라내요.", key:(7, [.maskCommand]))
        case .selectAll:
            return Definition(name:"전체 선택", icon:"selection.pin.in.out", detail:"⌘A · 내용을 모두 선택해요.", key:(0, [.maskCommand]))
        case .undo:
            return Definition(name:"실행 취소", icon:"arrow.uturn.backward", detail:"⌘Z · 마지막 작업을 취소해요.", key:(6, [.maskCommand]))
        case .redo:
            return Definition(name:"다시 실행", icon:"arrow.uturn.forward", detail:"⇧⌘Z · 취소한 작업을 다시 실행해요.", key:(6, [.maskCommand, .maskShift]))
        case .find:
            return Definition(name:"찾기", icon:"magnifyingglass", detail:"⌘F · 현재 문서에서 검색해요.", key:(3, [.maskCommand]))
        case .save:
            return Definition(name:"저장", icon:"square.and.arrow.down", detail:"⌘S · 현재 문서를 저장해요.", key:(1, [.maskCommand]))
        case .spotlight:
            return Definition(name:"Spotlight", icon:"magnifyingglass.circle", detail:"⌘Space · Spotlight 검색을 열어요.", key:(49, [.maskCommand]))
        case .captureRegion:
            return Definition(name:"영역 캡처", icon:"crop", detail:"⇧⌘4 · 화면에서 캡처할 영역을 선택해요.", key:(21, [.maskCommand, .maskShift]))
        case .captureTools:
            return Definition(name:"캡처 도구", icon:"camera.viewfinder", detail:"⇧⌘5 · 화면 캡처와 녹화 도구를 열어요.", key:(23, [.maskCommand, .maskShift]))
        case .emoji:
            return Definition(name:"이모티콘", icon:"face.smiling", detail:"⌃⌘Space · 이모티콘 및 기호를 열어요.", key:(49, [.maskControl, .maskCommand]))
        }
    }
}
struct Chord: Codable,Equatable {
    var code:UInt16
    var flags:UInt64
    var title:String
    init?(_ event:NSEvent) {
        let f=event.modifierFlags.intersection([.command,.control,.option,.shift])
        guard !f.intersection([.command,.control,.option]).isEmpty else { return nil }
        let special:[UInt16:String]=[36:"↩",48:"⇥",49:"Space",51:"⌫",123:"←",124:"→",125:"↓",126:"↑"]
        guard let key=special[event.keyCode] ?? event.charactersIgnoringModifiers?.uppercased(), !key.isEmpty else{return nil}
        code=event.keyCode; flags=UInt64(f.rawValue)
        title=(f.contains(.control) ? "⌃":"") + (f.contains(.option) ? "⌥":"") +
              (f.contains(.shift) ? "⇧":"") + (f.contains(.command) ? "⌘":"") + key
    }
}
struct BindingRule: Codable,Equatable {
    var action:Command = .none
    var enabled=true
    var chord:Chord?
    var requiresOption=false
    var ready:Bool {action != .none && (action != .shortcut || chord != nil)}
    var title:String { action == .shortcut ? chord?.title ?? "단축키 지정" : action.name }
}
struct Profile: Codable,Equatable {
    var mappings:[String:BindingRule]=[:]
    var distance=0.15
    func candidate(_ gesture:GestureID, option:@autoclosure () -> Bool) -> BindingRule? {
        guard let rule=mappings[gesture.id],rule.ready,rule.enabled,!rule.requiresOption || option() else {return nil}
        return rule
    }
}
// Keep the existing integer values in bindings.json stable.
enum EditorTheme:Int,CaseIterable {
    case dracula = 4, vim = 0, mint = 1, iris = 2, amber = 3
}
struct Preferences:Codable, Equatable {
    var pad=Profile()
    var mouse=Profile()
    var active=false
    var theme=EditorTheme.dracula.rawValue
    func enabledRule(_ surface:Surface,_ gesture:GestureID)->BindingRule? {
        guard active, let rule=self[surface].mappings[gesture.id],rule.enabled,rule.ready else{return nil}
        return rule
    }
    var needsClickInput:Bool {
        active && (needsPressureInput || Surface.allCases.contains { device in
            device.gestures.contains { $0.motion == .click && enabledRule(device,$0) != nil }
        })
    }
    var needsPressureInput:Bool {
        active && (1...5).contains { enabledRule(.pad,GestureID($0,.forceClick)) != nil }
    }
    var needsAccess:Bool {
        needsClickInput || (active && Surface.allCases.contains{surface in
            self[surface].mappings.values.contains{$0.enabled && $0.ready && $0.action != .previous}
        })
    }
    subscript(_ device:Surface)->Profile {
        get { device == .pad ? pad : mouse }
        set { if device == .pad { pad=newValue } else {mouse=newValue} }
    }
}
struct Point {
    var id:Int
    var x:Double
    var y:Double
    init(_ id:Int,_ x:Double,_ y:Double){self.id=id;self.x=x;self.y=y}
}

// Count the largest stable group and compare the same contacts across frames.
// A tap is recognized on release, and a swipe latches until *all* fingers lift.
struct Detector {
    var start:Double?
    var group:[Point]=[]
    var began=0.0, travel=0.0, last=0.0
    var block=false, fired=false, hadButton=false
    var side:Motion?
    var released:Int?
    var firstLift:Double?
    var firstID:Int?
    var maxCount=0
    private(set) var contacts:[Point]=[]
    var downCount:Int { contacts.count }
    func eligibleForClick(at now:Double)->Bool {
        (1...5).contains(downCount) && maxCount==downCount && !block && !fired && released==nil &&
        (downCount == 1 || travel < 0.058) && now >= last-0.020 && now-last <= 0.14
    }
    mutating func feed(_ points:[Point], at t:Double, threshold:Double, button:Bool=false,
                       surface:Surface = .pad, enabled:(GestureID)->Bool = { _ in true })->GestureID? {
        if t<last || t-last>1.2 { self=Self() }
        last=t
        contacts=points
        if points.isEmpty {
            defer {self=Self()}
            guard !button, !block, !fired, !hadButton, maxCount>=1, travel<0.045 else {return nil}
            let lift = firstLift ?? t
            if let start, began-start < 0.095, side == nil, (0.50...1.10).contains(lift-began),
               t-lift < 0.12, travel < 0.032 {
                return GestureID(maxCount,.hold)
            }
            guard t-began<0.31, t-began>0.022 else {return nil}
            if let side, maxCount==2, released == firstID {return GestureID(2,side)}
            guard let start, t-start<0.30, began-start<0.095 else {return nil}
            return GestureID(maxCount,.tap).resolvingCorner(at:group,enabled:enabled)
        }
        if start==nil { start=t; firstID=points.first?.id }
        hadButton = hadButton || button
        guard !block, !fired, !hadButton else {return nil}
        if points.count > 5 {block=true; return nil}
        if firstLift != nil && points.count >= maxCount {block=true;return nil}
        if points.count > maxCount {
            let previous=group
            group=points; maxCount=points.count; began=t; travel=0
            if points.count==2, previous.count==1, t-(start ?? t)>=0.065,
               let old=points.first(where:{$0.id==firstID}),let other=points.first(where:{$0.id != firstID}),
               abs(old.x-other.x)>0.075 {
                side=old.x>other.x ? .tipLeft:.tipRight
            } else {side=nil}
            return nil
        }
        if points.count<maxCount {
            if firstLift == nil { firstLift=t }
            for p in points {
                guard let old=group.first(where:{$0.id==p.id}) else {block=true;return nil}
                travel=max(travel,hypot(p.x-old.x,p.y-old.y))
            }
            if points.count==1 && released==nil {released=points[0].id}
            return nil
        }
        if released != nil {block=true;return nil}
        var dx=0.0,dy=0.0
        var steps:[(Double,Double)]=[]
        for p in group {
            guard let q=points.first(where:{$0.id==p.id}) else {block=true;return nil}
            dx+=q.x-p.x; dy+=q.y-p.y
            travel=max(travel,hypot(q.x-p.x,q.y-p.y))
            steps.append((q.x-p.x,q.y-p.y))
        }
        dx/=Double(maxCount); dy/=Double(maxCount)
        guard t-began>=0.038, t-began<0.85 else{return nil}
        if maxCount >= 2, surface == .pad, travel >= 0.05, let motion=transform(steps,dx,dy) {
            fired=true
            return GestureID(maxCount,motion)
        }
        let major=max(abs(dx),abs(dy)), minor=min(abs(dx),abs(dy))
        guard hypot(dx,dy)>=threshold else{return nil}
        if minor >= major*0.55 {
            let diagonal=GestureID(maxCount,dy>0 ? (dx>0 ? .upRight:.upLeft) : (dx>0 ? .downRight:.downLeft))
            // Keep the original cardinal tolerance when no diagonal is assigned.
            if enabled(diagonal) {
                guard steps.allSatisfy({ $0.0/dx > 0.35 && $0.1/dy > 0.35 }) else{return nil}
                fired=true
                return diagonal
            }
            if minor >= major*0.76 {return nil}
        }
        guard major>=threshold else{return nil}
        let horizontal=abs(dx)>abs(dy)
        let shift=horizontal ? dx:dy
        guard steps.allSatisfy({ (horizontal ? $0.0:$0.1)/shift > 0.40 }) else{return nil}
        let swipe=GestureID(maxCount,horizontal ? (dx>0 ? .right:.left) : (dy>0 ? .up:.down))
        // Ordinary pointer travel must not latch a swipe and prevent a later click or TipTap.
        guard maxCount > 1 || enabled(swipe) else {return nil}
        fired=true
        return swipe
    }

    // Fit the same scale and rotation to all contacts around their centroid.
    // Reject translation, a stray finger and ambiguous combinations of motions.
    private func transform(_ steps:[(Double,Double)],_ dx:Double,_ dy:Double)->Motion? {
        let n=Double(group.count)
        let cx=group.reduce(0.0) { $0+$1.x }/n, cy=group.reduce(0.0) { $0+$1.y }/n
        var radius2=0.0, dot=0.0, cross=0.0, motion2=0.0
        for (p,step) in zip(group,steps) {
            let x=p.x-cx, y=p.y-cy, u=step.0-dx, v=step.1-dy
            radius2 += x*x+y*y
            dot += x*u+y*v
            cross += x*v-y*u
            motion2 += u*u+v*v
        }
        guard radius2 > n*0.0025, motion2 > n*0.0025,
              hypot(dx,dy) < sqrt(motion2/n)*0.70,
              dot*dot+cross*cross > 0.80*radius2*motion2 else {return nil}
        let scale=hypot(radius2+dot,cross)/radius2
        let angle=atan2(cross,radius2+dot)
        if abs(angle)<0.30, abs(scale-1)>0.20, abs(scale-1)*sqrt(radius2/n)>=0.06 {
            return scale<1 ? .pinch:.spread
        }
        if group.count==2, abs(angle)>=0.42, abs(scale-1)<0.20 {
            return angle>0 ? .counterclockwise:.clockwise
        }
        return nil
    }
}
