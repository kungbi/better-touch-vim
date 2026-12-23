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
        let counts = device == .pad ? 1...4 : 2...3
        return counts.flatMap { count in
            var motions: [Motion] = []
            if count == 3 { motions.append(.click) }
            if device == .pad { motions.append(.forceClick) }
            if count >= 2 { motions += [.tap, .left, .right, .up, .down] }
            if count == 2 { motions += [.tipLeft, .tipRight] }
            return motions.map { GestureID(count, $0) }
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
        return gestures[index - 1].motion.family != gesture.motion.family
    }
}

enum Motion: String, Codable {
    case tap, click, forceClick, left, right, up, down, tipLeft, tipRight
    enum Family { case press, swipe, tipTap }
    var family: Family {
        switch self {
        case .tap, .click, .forceClick: return .press
        case .left, .right, .up, .down: return .swipe
        case .tipLeft, .tipRight: return .tipTap
        }
    }
    var label: String {
        switch self {
        case .left: return "왼쪽 쓸기"
        case .right: return "오른쪽 쓸기"
        case .up: return "위로 쓸기"
        case .down: return "아래로 쓸기"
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
        case .tipLeft: return "arrow.left.to.line"
        case .tipRight: return "arrow.right.to.line"
        }
    }
}
struct GestureID: Hashable, Identifiable {
    let count: Int
    let motion: Motion
    init(_ n:Int, _ m: Motion) {count=n; motion=m}
    var id: String { "\(count).\(motion.rawValue)" }
    var tip: Bool { motion == .tipLeft || motion == .tipRight }
    var title: String { tip ? motion.label : "\(count)손가락 " + motion.label }
    var hint: String {
        if motion == .forceClick {
            return "손가락 \(count)개로 트랙패드를 클릭하고, 두 번째 딸깍이 느껴질 때까지 조금 더 눌렀다가 놓으세요."
        }
        if motion == .click {return "세 손가락을 가만히 올린 채 한 번 눌러 클릭하고 바로 놓으세요. 세게 누를 필요는 없어요."}
        if tip { return "한 손가락을 올리고 옆을 다른 손가락으로 톡 두드린 뒤 두 손가락을 떼세요." }
        if motion == .tap { return "누르지 말고 손가락 \(count)개를 동시에 가볍게 댔다 떼세요." }
        let direction = [Motion.left:"왼쪽으로", .right:"오른쪽으로", .up:"위로", .down:"아래로"][motion] ?? "화살표 방향으로"
        return "손가락 \(count)개를 나란히 대고 \(direction) 쓸어 보세요."
    }
}
enum Command: String, Codable, CaseIterable, Identifiable {
    case none, left, right, top, bottom, maximize, restore, center, minimize, previous, desktop, expose, cycle, shortcut, closeHovered, closeFocused, minimizeHovered
    var id:String {rawValue}
    var targetsPointer: Bool { self == .minimizeHovered || self == .closeHovered }
    var name:String {
        switch self {
        case .closeHovered: return "커서 아래 창 닫기"
        case .closeFocused: return "활성 창 닫기"
        case .none: return "할당 안 함"
        case .left: return "왼쪽 절반"
        case .right: return "오른쪽 절반"
        case .top: return "위쪽 절반"
        case .bottom: return "아래쪽 절반"
        case .maximize: return "창 최대화"
        case .restore: return "크기 복원"
        case .center: return "가운데 배치"
        case .minimize: return "활성 창 최소화"
        case .minimizeHovered: return "커서 아래 창 최소화"
        case .previous: return "직전 앱 전환"
        case .desktop: return "Mission Control"
        case .expose: return "앱 윈도우 보기"
        case .cycle: return "다음 창 전환"
        case .shortcut: return "사용자 단축키"
        }
    }
    var icon: String {
        switch self {
        case .closeHovered: return "cursorarrow.click"
        case .closeFocused: return "xmark.circle"
        case .none: return "minus"
        case .left: return "rectangle.lefthalf.filled"
        case .right: return "rectangle.righthalf.filled"
        case .top: return "rectangle.tophalf.filled"
        case .bottom: return "rectangle.bottomhalf.filled"
        case .maximize: return "arrow.up.left.and.arrow.down.right"
        case .restore: return "arrow.uturn.backward"
        case .center: return "viewfinder"
        case .minimize: return "minus.circle"
        case .minimizeHovered: return "cursorarrow"
        case .previous: return "arrow.left.arrow.right"
        case .desktop: return "rectangle.3.group"
        case .expose: return "square.stack"
        case .cycle: return "macwindow.on.rectangle"
        case .shortcut: return "keyboard"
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
        needsPressureInput || Surface.allCases.contains{enabledRule($0,GestureID(3,.click)) != nil}
    }
    var needsPressureInput:Bool {
        active && (1...4).contains { enabledRule(.pad,GestureID($0,.forceClick)) != nil }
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
    var firstID:Int?
    var maxCount=0
    private(set) var downCount=0
    func eligibleForClick(at now:Double)->Bool {
        (1...4).contains(downCount) && maxCount==downCount && !block && !fired && released==nil &&
        travel < 0.058 && now >= last-0.020 && now-last <= 0.14
    }
    mutating func feed(_ points:[Point], at t:Double, threshold:Double, button:Bool=false)->GestureID? {
        if t<last || t-last>1.2 { self=Self() }
        last=t
        downCount=points.count
        if points.isEmpty {
            defer {self=Self()}
            guard !button, !block, !fired, !hadButton, maxCount>=2, travel<0.045, t-began<0.31, t-began>0.022 else {return nil}
            if let side, maxCount==2, released == firstID {return GestureID(2,side)}
            guard let start, t-start<0.30, began-start<0.095 else {return nil}
            return GestureID(maxCount,.tap)
        }
        if start==nil { start=t; firstID=points.first?.id }
        hadButton = hadButton || button
        guard !block, !fired, !hadButton else {return nil}
        if points.count>4 {block=true; return nil}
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
        guard maxCount>=2 else{return nil}
        if points.count<maxCount {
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
        guard t-began>=0.038, t-began<0.85, max(abs(dx),abs(dy))>=threshold else{return nil}
        let horizontal=abs(dx)>abs(dy)
        guard min(abs(dx),abs(dy))<max(abs(dx),abs(dy))*0.76 else{return nil}
        let shift=horizontal ? dx:dy
        guard steps.allSatisfy({ (horizontal ? $0.0:$0.1)/shift > 0.40 }) else{return nil}
        fired=true
        return GestureID(maxCount,horizontal ? (dx>0 ? .right:.left) : (dy>0 ? .up:.down))
    }
}
