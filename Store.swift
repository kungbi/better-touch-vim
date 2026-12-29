import SwiftUI
import ApplicationServices

private weak var receiver: Store?
private func onFrame(_ kind:Int32,_ count:Int32,_ data:UnsafePointer<VTPoint>?,_ time:Double) {
    guard let data,let device=Surface(rawValue:Int(kind)) else {return}
    let frame=UnsafeBufferPointer(start:data,count:Int(count)).map {Point(Int($0.id),Double($0.x),Double($0.y))}
    DispatchQueue.main.async {receiver?.process(device,frame,time)}
}

final class Store: ObservableObject {
    private static let support=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
    static let folder=support.appendingPathComponent(BetterTouchVim.beta ? "VimTouch Beta":"VimTouch")
    static let url=folder.appendingPathComponent("bindings.json")
    @Published var config=Preferences() {didSet {
        save()
        if !mock && clicks.store != nil {refreshClickAccess()}
    }}
    @Published var clickReady=false
    var blockedByPermission:Bool {config.needsAccess && !trusted}
    var needsClickRepair:Bool {config.needsClickInput && trusted && !clickReady}
    func refreshClickAccess(){
        if mock {return}
        let access=AXIsProcessTrusted()
        if access != trusted {trusted=access}
        clicks.refresh()
        let ready=clicks.installed
        if ready != clickReady {clickReady=ready}
    }
    @Published var surface=Surface.pad
    @Published var current=GestureID(3,.left)
    @Published var devices=0
    @Published var trusted=AXIsProcessTrusted()
    @Published var message="설정 창에서는 동작을 실행하지 않고 입력만 표시해요."
    @Published var live:[Point]=[]
    @Published var lastID:String?
    @Published var error:String?
    @Published var previous:Preferences?
    @Published var search="" {
        didSet {
            if searching {
                let results = matches
                if !results.contains(current), let first = results.first { current = first }
            } else if oldValue.contains(where: { !$0.isWhitespace }) {
                if !rule(current).ready { allGestures=true }
                expandCurrentGroup()
            }
        }
    }
    // Folding is an editor preference for the session, never an input filter.
    private struct Scope: Hashable {
        let surface: Surface
        let all: Bool
    }
    @Published private var openGroups: [Scope: Set<Int>] = [:]
    @Published var allGestures=false
    @Published var finding=false
    @Published var focusSearch=false
    private var findTimeout:DispatchWorkItem?
    private var lastSelection:(Surface,GestureID)?
    private var selection:[Surface:GestureID]=[:]
    @Published var recording=false
    @Published var recordingHint=""
    @Published var settings=false
    @Published var confirmReset=false
    var detectors=[Detector(),Detector()]
    var lastFrame=[0.0,0.0]
    var wasTesting=[false,false]
    var lastAction=Date.distantPast
    var physicalTime=Date.distantPast
    private let actions=Actions()
    private let clicks=ClickInput()
    var pendingClick:CapturedClick?
    private var observer:NSObjectProtocol?
    private var wake:NSObjectProtocol?
    private var poll:Timer?
    private var flash:DispatchWorkItem?
    private var mock=false
    private var canSave=true
    private var keyMonitor:Any?
    init(preview:Bool=false) {
        mock=preview
        if preview {devices=3; return}
        // A side-by-side build can read the installed mappings once. Keep its
        // global actions off until explicitly enabled and save only in its own folder.
        let seed=BetterTouchVim.beta && !FileManager.default.fileExists(atPath:Self.url.path)
        let input=seed ? Self.support.appendingPathComponent("VimTouch/bindings.json"):Self.url
        if FileManager.default.fileExists(atPath:input.path) {
            do {
                var loaded=try JSONDecoder().decode(Preferences.self,from:Data(contentsOf:input))
                if seed {loaded.active=false}
                config=loaded
            }
            catch {canSave=seed;self.error="설정 파일을 읽지 못했어요. 기존 파일을 보존하고 임시 설정으로 실행 중이에요."}
        }
        if registered.isEmpty && !config.mouse.mappings.isEmpty {surface = .mouse}
        if !rule(current).ready {current=registered.first ?? current}
        if seed {showAll(true)}
    }
    func start() {
        if mock {return}
        reconnect()
        clicks.start(self)
        refreshClickAccess()
        observer=NotificationCenter.default.addObserver(forName:NSApplication.didBecomeActiveNotification,object:nil,queue:.main) { [weak self] _ in
            self?.refreshClickAccess()
            self?.detectors=[Detector(),Detector()]
        }
        wake=NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.didWakeNotification,object:nil,queue:.main){ [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline:.now()+1.5){self?.reconnect()}
        }
        poll=Timer.scheduledTimer(withTimeInterval:2,repeats:true) { [weak self] _ in
            guard let self else{return}
            self.refreshClickAccess()
            if !self.live.isEmpty && Date().timeIntervalSince(self.physicalTime)>1.5 {self.live=[]}
        }
        keyMonitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){ [weak self] e in
            guard let self, NSApp.keyWindow != nil else{return e}
            if self.recording {
                if e.keyCode == 53 { self.recording=false; return nil }
                if let c=Chord(e) {
                    var b=self.rule(self.current); b.action = .shortcut; b.chord=c; b.enabled=true
                    self.change(self.current,b); self.recording=false
                } else { self.recordingHint="⌘, ⌃, ⌥ 중 하나와 다른 키를 함께 눌러 주세요." }
                return nil
            }
            guard !self.settings,!self.confirmReset, NSApp.keyWindow?.attachedSheet == nil else {return e}
            let modifiers=e.modifierFlags.intersection([.command,.control,.option,.shift])
            if e.keyCode==3 && modifiers == .command {self.focusSearch=true;return nil}
            if e.keyCode==53 {
                if self.finding {self.endFind();return nil}
                if self.focusSearch || !self.search.isEmpty {self.search="";self.focusSearch=false;return nil}
            }
            if self.focusSearch || (NSApp.keyWindow?.firstResponder is NSTextView) {return e}
            if e.keyCode==6 && modifiers == .command {self.undo();return nil}
            guard modifiers.isEmpty else {return e}
            switch e.keyCode {
            case 38,125: self.move(1)
            case 40,126: self.move(-1)
            case 4: self.select(.pad)
            case 37: self.select(.mouse)
            default:return e
            }
            return nil
        }
    }
    func stop(){
        endFind()
        clicks.stop()
        VTDisconnect(); receiver=nil; poll?.invalidate()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let observer {NotificationCenter.default.removeObserver(observer)}
        if let wake {NSWorkspace.shared.notificationCenter.removeObserver(wake)}
    }
    func reconnect(){
        receiver=self;pendingClick=nil
        detectors=[Detector(),Detector()]
        lastFrame=[0,0]; live=[]
        devices=Int(VTConnect(onFrame))
        refreshClickAccess()
        if devices<0 {message="이 macOS 버전의 터치 드라이버를 불러올 수 없어요."}
        else if devices==0 {message="기기 연결을 확인한 후 다시 검색하세요."}
        else { message="편집기에서는 손짓을 시험할 수 있어요." }
    }
    func save(){
        if mock || !canSave {return}
        do {
            try FileManager.default.createDirectory(at:Self.folder,withIntermediateDirectories:true)
            let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
            try encoder.encode(config).write(to:Self.url,options:.atomic)
            error=nil
        } catch {self.error="저장 실패 · "+error.localizedDescription}
    }
    func connected(_ device:Surface)->Bool {devices>0 && devices & (1<<device.rawValue) != 0}
    var active:Bool {config.active}
    func setEnabled(_ on:Bool){
        defer {refreshClickAccess()}
        config.active=on; detectors=[Detector(),Detector()]
        if on && blockedByPermission {message="창 제어와 단축키를 사용하려면 손쉬운 사용 권한을 허용하세요."}
        else {message=on ? "다른 앱으로 전환한 뒤 제스처를 사용하세요.":"동작 실행을 멈췄어요. 설정 창에서 손짓을 시험할 수 있어요."}
    }
    func permission(){
        defer {refreshClickAccess()}
        let key=kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        trusted=AXIsProcessTrustedWithOptions([key:true] as CFDictionary)
        if !trusted,let link=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {NSWorkspace.shared.open(link)}
    }
    var registered:[GestureID] { surface.gestures.filter{rule($0).ready} }
    var available:[GestureID] { surface.gestures.filter{!rule($0).ready} }
    var searching: Bool { search.contains { !$0.isWhitespace } }
    var groups: [FingerGroup] { FingerGroup.grouped(matches) }
    var addGroups: [FingerGroup] { FingerGroup.grouped(available) }

    private var expanded: Set<Int> {
        get {
            let scope = Scope(surface: surface, all: allGestures)
            if let counts = openGroups[scope] { return counts }
            return allGestures ? [current.count] : Set(surface.gestures.map(\.count))
        }
        set { openGroups[Scope(surface: surface, all: allGestures)] = newValue }
    }
    func isExpanded(_ count: Int) -> Bool { searching || expanded.contains(count) }
    func toggleGroup(_ count: Int) {
        guard !searching else { return }
        if isExpanded(count) { expanded.remove(count) }
        else { expanded.insert(count) }
    }
    private func expandCurrentGroup() {
        if !isExpanded(current.count) { expanded.insert(current.count) }
    }

    var matches:[GestureID] {
        var q=search.filter{!$0.isWhitespace}.lowercased()
        if q.isEmpty { return allGestures ? surface.gestures : registered }
        for (index, name) in ["한","두","세","네","다섯"].enumerated() where q.hasPrefix(name+"손가락") {
            q = String(index + 1) + q.dropFirst(name.count)
        }
        return surface.gestures.filter{ g in
            let group = "\(g.count)손가락"
            let swipe = g.motion.family == .swipe || g.motion.family == .diagonal
            let kind = swipe ? "쓸기" : g.tip ? "팁탭" : g.motion.label
            var labels = [group + g.label, group + kind, rule(g).title, g.id] +
                g.motion.keywords.split(separator:" ").map { group + $0 }
            if let corner = g.corner {
                for name in ["코너", "모서리", "corner"] {
                    let action = name == "corner" ? g.motion.rawValue : g.motion.label
                    labels += [group + name + action, corner.label + name + action, corner.shortName + name + action]
                }
                labels += [group + corner.label + g.motion.label, group + corner.shortName + g.motion.label]
            }
            return labels.contains { $0.filter { !$0.isWhitespace }.lowercased().contains(q) }
        }
    }
    func select(_ device:Surface){
        guard surface != device else{return}
        selection[surface]=current
        endFind(); search=""; focusSearch=false
        surface=device
        let initial=device == .pad ? GestureID(3,.left):GestureID(2,.tipLeft)
        let saved=selection[device] ?? initial
        allGestures=false
        current=rule(saved).ready ? saved : registered.first ?? initial
        expandCurrentGroup()
        live=[]; lastID=nil; recording=false
    }
    func choose(_ g:GestureID) {
        guard surface.gestures.contains(g) else{return}
        endFind();focusSearch=false
        if !rule(g).ready {allGestures=true}
        current=g
        expandCurrentGroup()
    }
    func showAll(_ all:Bool) {
        search="";focusSearch=false;allGestures=all
        if !all && !rule(current).ready,let first=registered.first {current=first}
        expandCurrentGroup()
    }
    func move(_ n:Int) {
        let list=matches
        guard !list.isEmpty else {return}
        let i=list.firstIndex(of:current) ?? (n>0 ? -1:list.count)
        choose(list[min(max(0,i+n),list.count-1)])
    }
    func beginFind(){
        if finding {endFind();return}
        focusSearch=false;search=""
        finding=true
        detectors=[Detector(),Detector()]
        let task=DispatchWorkItem { [weak self] in self?.endFind() }
        findTimeout=task
        DispatchQueue.main.asyncAfter(deadline:.now()+12,execute:task)
    }
    func endFind(){findTimeout?.cancel(); findTimeout=nil; finding=false}
    func reveal(_ s:Surface,_ g:GestureID){
        select(s);search="";choose(g)
    }
    func rule(_ g:GestureID)->BindingRule {
        config[surface].mappings[g.id] ?? BindingRule(requiresOption:g.defaultsToOption)
    }
    func change(_ g:GestureID,_ b:BindingRule){
        guard surface.gestures.contains(g),rule(g) != b else {return}
        lastSelection=(surface,g); previous=config
        config[surface].mappings[g.id]=b.ready ? b:nil
        if !b.ready && !allGestures && current==g {current=registered.first ?? g; expandCurrentGroup()}
        if searching && !matches.contains(g) {search="";allGestures=true;expandCurrentGroup()}
        if error==nil {message="저장됨  ·  "+g.title+"  →  "+(b.ready ? b.title:"연결 해제")}
    }
    func assign(_ action:Command) {
        endFind();focusSearch=false
        if action == .shortcut {
            recordingHint="새 단축키를 누르세요. Esc로 취소할 수 있어요."
            recording=true;return
        }
        if action == .none {change(current,BindingRule()); return}
        var b=rule(current); b.action=action; b.enabled=true; b.chord=nil
        change(current,b)
    }
    func restoreDefaults(){
        lastSelection=(surface,current);previous=config
        config[surface]=Profile();showAll(false)
        if error==nil {message="이 기기의 등록을 모두 지웠어요."}
    }
    func undo(){
        guard let p=previous, let (device,g)=lastSelection else{return}
        config[device]=p[device];previous=nil;lastSelection=nil
        reveal(device,g);message="마지막 변경을 되돌렸어요."
    }
    func process(_ s:Surface,_ pts:[Point],_ time:Double) {
        let index=s.rawValue
        let testing=mock || NSApp.isActive
        guard testing || active else {return}
        if testing != wasTesting[index] {
            detectors[index]=Detector()
            wasTesting[index]=testing
        }
        if testing && s==surface && (pts.isEmpty || time-lastFrame[index] > 0.03) {
            if !pts.isEmpty || !live.isEmpty {live=pts;physicalTime=Date()}
            lastFrame[index]=time
        }
        let pressed = pendingClick?.device==s || (!mock && NSEvent.pressedMouseButtons != 0)
        let profile=config[s], discover=finding
        guard let g=detectors[index].feed(pts,at:time,threshold:profile.distance,button:pressed,surface:s,
                                         enabled:{ gesture in
            if discover { return true }
            return profile.candidate(gesture,option:testing || NSEvent.modifierFlags.contains(.option)) != nil
        }),
              s.gestures.contains(g) else {return}
        // Take the pointer location once when the gesture crosses its threshold.
        // Mission Control may still report the editor as the front application.
        if !mock, !finding, trusted, let rule = config.enabledRule(s,g),
           rule.action.targetsPointer, let point = CGEvent(source:nil)?.location {
            let hit = MissionControl.layout().hit(at:point)
            handle(s,g,testing:testing && hit == .desktop,cursor:point,initial:hit)
        } else {
            handle(s,g,testing:testing)
        }
    }

    // The second haptic stage can fall back to 1 or 0 before mouse-up.
    // Latch it for this single press and dispatch only when released.
    func pressureStage(_ stage:Int, at time:Double)->Bool {
        guard let click=pendingClick, click.device == .pad, !click.secondary, stage == 2,
              !click.dragged, (0...1.8).contains(time-click.time) else {return false}
        if !click.deep {
            let d=detectors[Surface.pad.rawValue]
            guard d.downCount == click.count, time-d.last <= 0.14,
                  CapturedClick.source(detectors,at:time) == .pad else {
                pendingClick?.dragged=true
                return false
            }
            pendingClick?.deep=true
        }
        return click.force != nil || click.discovery || click.preview
    }

    // Never run cross-process AX calls synchronously inside the event tap.
    func mouseEvent(_ type:CGEventType,location:CGPoint,at time:Double,option:Bool)->Bool {
        let testing=mock || NSApp.isActive
        let secondary = type == .rightMouseDown || type == .rightMouseUp || type == .rightMouseDragged
        if let click=pendingClick, click.secondary != secondary {return false}
        if type == .leftMouseDown || type == .rightMouseDown {
            pendingClick=nil
            guard (testing || (active && trusted && !finding)), !settings,!recording,!confirmReset,
                  let s=CapturedClick.source(detectors,at:time) else{return false}
            let count=detectors[s.rawValue].downCount
            detectors[s.rawValue].hadButton=true
            let profile=config[s]
            let discovery=testing && finding
            let gesture=GestureID(count,.click).resolvingCorner(at:detectors[s.rawValue].contacts) {
                discovery || profile.candidate($0,option:testing || option) != nil
            }
            // An ordinary right-click must still open context menus.
            if secondary && count == 1 && gesture.corner == nil {return false}
            let normal=profile.candidate(gesture,option:testing || option)
            let forceGesture=GestureID(count,.forceClick)
            let force=secondary || s != .pad ? nil : profile.candidate(forceGesture,option:testing || option)
            let preview=testing && !secondary && !discovery && surface == .pad && s == .pad && current == forceGesture
            guard normal != nil || force != nil || discovery || preview else{return false}
            var click=CapturedClick(device:s,origin:location,time:time,normalGesture:gesture,secondary:secondary,normal:normal,force:force,
                                    testing:testing,discovery:discovery,preview:preview)
            if !mock, !discovery, active, trusted,
               normal?.action.targetsPointer == true || force?.action.targetsPointer == true {
                click.overviewPress = MissionControl.Press(at:location)
            }
            pendingClick=click
            return click.consumesButton
        }
        guard let click=pendingClick else{return false}
        if type == .leftMouseDragged || type == .rightMouseDragged {
            if !click.stationary(location) {pendingClick?.dragged=true}
            return click.consumesButton
        }
        guard type == .leftMouseUp || type == .rightMouseUp else{return false}
        pendingClick=nil
        if click.completed(location,at:time), testing==click.testing {
            finishClick(click,option:option,at:time)
        }
        return click.consumesButton
    }

    private func finishClick(_ click:CapturedClick,option:Bool,at time:Double) {
        let g=click.gesture
        guard click.device.gestures.contains(g) else {return}
        if click.discovery {
            if finding {handle(click.device,g,testing:true)}
            return
        }
        guard let rule=click.rule,config[click.device].mappings[g.id]==rule else {
            if click.preview && click.deep && current==g && surface == .pad && !finding && !settings {
                message="테스트  ·  트랙패드 \(g.title) 감지  ·  등록된 동작 없음"
            }
            return
        }
        if rule.action.targetsPointer, let press=click.overviewPress {
            let heldForPreview = click.deferredDown != nil
            press.finish { [weak self] initial in
                guard let self, self.trusted, NSApp.isActive == click.testing,
                      self.config.enabledRule(click.device,g) == rule, !self.finding else{return}
                // A quick release can beat the initial AX lookup. A withheld
                // press must never fall through to the desktop behind a preview.
                if heldForPreview, case .desktop = initial {return}
                let now=Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW))*1e-9
                guard now-time < 0.65 else{return}
                let testOnly=click.testing && initial == .desktop
                self.handle(click.device,g,testing:testOnly,cursor:click.origin,option:option,initial:initial)
            }
            return
        }
        if click.testing {handle(click.device,g,testing:true);return}
        DispatchQueue.main.async { [weak self] in
            guard let self,!NSApp.isActive,self.trusted,!self.finding,
                  self.config.enabledRule(click.device,g)==rule else{return}
            self.handle(click.device,g,testing:false,cursor:click.origin,option:option)
        }
    }

    private func handle(_ s:Surface,_ g:GestureID,testing:Bool,cursor:CGPoint?=nil,option:Bool?=nil,initial:MissionControl.Hit?=nil) {
        let b=config[s].mappings[g.id] ?? BindingRule()
        if testing {
            guard !settings && !recording && !confirmReset else{return}
            if !finding && !b.ready {return}
            if finding {reveal(s,g)}
            let result=b.ready ? (b.enabled ? b.title:"꺼짐"):"연결 안 됨"
            message="테스트  ·  \(s.title) \(g.title) → \(result)  ·  다른 앱에서 실행"
            if s==surface {
                lastID=g.id; flash?.cancel()
                let work=DispatchWorkItem{[weak self] in self?.lastID=nil}
                flash=work;DispatchQueue.main.asyncAfter(deadline:.now()+1.0,execute:work)
            }
            return
        }
        guard config.enabledRule(s,g) != nil,!recording,!settings,!confirmReset,!finding,
              !b.requiresOption || (option ?? NSEvent.modifierFlags.contains(.option)),
              Date().timeIntervalSince(lastAction)>0.35 else{return}
        lastAction=Date()
        let result=actions.execute(b,at:cursor,initial:initial)
        if case .preview = initial, result == nil {
            message="Mission Control  ·  \(s.title) \(g.title)  →  \(b.title)"
            return
        }
        message=result ?? "\(s.title)  ·  \(g.title)  →  \(b.title)"
    }
}
