import AppKit
import ApplicationServices

final class Actions {
    private var recent:[NSRunningApplication]=[]
    private var saved:[(AXUIElement,CGRect)]=[]
    private var observer:NSObjectProtocol?
    init() {
        let ws=NSWorkspace.shared
        if let active=ws.frontmostApplication { track(active) }
        observer=ws.notificationCenter.addObserver(forName:NSWorkspace.didActivateApplicationNotification,object:nil,queue:.main) { [weak self] event in
            if let app=event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {self?.track(app)}
        }
    }
    deinit {if let observer {NSWorkspace.shared.notificationCenter.removeObserver(observer)}}
    private func track(_ app:NSRunningApplication) {
        guard app.activationPolicy == .regular, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {return}
        recent.removeAll{$0.isTerminated || $0.processIdentifier==app.processIdentifier}
        recent.insert(app,at:0)
        recent=Array(recent.prefix(10))
    }
    static func target(_ cmd:Command, _ r:CGRect, _ bounds:CGRect)->CGRect {
        let half=floor(bounds.width/2), tall=floor(bounds.height/2)
        let third=floor(bounds.width/3), twoThirds=floor(2*bounds.width/3)
        func columns(_ start:CGFloat, _ end:CGFloat)->CGRect {
            CGRect(x:bounds.minX+start,y:bounds.minY,width:end-start,height:bounds.height)
        }
        switch cmd {
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            let right = cmd == .topRight || cmd == .bottomRight
            let bottom = cmd == .bottomLeft || cmd == .bottomRight
            return CGRect(x:bounds.minX+(right ? half:0), y:bounds.minY+(bottom ? tall:0),
                          width:right ? bounds.width-half:half, height:bottom ? bounds.height-tall:tall)
        case .leftThird: return columns(0,third)
        case .centerThird: return columns(third,twoThirds)
        case .rightThird: return columns(twoThirds,bounds.width)
        case .leftTwoThirds: return columns(0,twoThirds)
        case .rightTwoThirds: return columns(third,bounds.width)
        case .left: return CGRect(x:bounds.minX,y:bounds.minY,width:half,height:bounds.height)
        case .right: return CGRect(x:bounds.minX+half,y:bounds.minY,width:bounds.width-half,height:bounds.height)
        case .top: return CGRect(x:bounds.minX,y:bounds.minY,width:bounds.width,height:tall)
        case .bottom: return CGRect(x:bounds.minX,y:bounds.minY+tall,width:bounds.width,height:bounds.height-tall)
        case .center:
            let w=min(bounds.width,r.width),h=min(bounds.height,r.height)
            return CGRect(x:floor(bounds.midX-w/2),y:floor(bounds.midY-h/2),width:w,height:h)
        case .maximize: return bounds
        default: return r
        }
    }
    // Preserve relative position and size even when the displays have different resolutions.
    private static func transfer(_ window:CGRect, from source:CGRect, to destination:CGRect)->CGRect {
        func axis(_ origin:CGFloat,_ size:CGFloat,_ start:CGFloat,_ length:CGFloat,_ dest:CGFloat,_ span:CGFloat) -> (CGFloat,CGFloat) {
            let scale=span/length
            let width=min(span,max(1,(size*scale).rounded()))
            let offset=min(span-width,max(0,((origin-start)*scale).rounded()))
            return (dest+offset,width)
        }
        let (x,w)=axis(window.minX,window.width,source.minX,source.width,destination.minX,destination.width)
        let (y,h)=axis(window.minY,window.height,source.minY,source.height,destination.minY,destination.height)
        return CGRect(x:x,y:y,width:w,height:h)
    }
    private func send(_ key:UInt16,_ flags:CGEventFlags)->String? {
        guard let down=CGEvent(keyboardEventSource:nil,virtualKey:key,keyDown:true),
              let up=CGEvent(keyboardEventSource:nil,virtualKey:key,keyDown:false) else {return "키 입력을 만들 수 없어요."}
        down.flags=flags; up.flags=flags
        down.post(tap:.cghidEventTap); up.post(tap:.cghidEventTap)
        return nil
    }
    private func read(_ win:AXUIElement,_ attr:String)->CFTypeRef? {
        var value:CFTypeRef?
        guard AXUIElementCopyAttributeValue(win,attr as CFString,&value) == .success else{return nil}
        return value
    }
    private func child(_ item:AXUIElement,_ attribute:String)->AXUIElement? {
        guard let raw=read(item,attribute),CFGetTypeID(raw)==AXUIElementGetTypeID() else{return nil}
        return (raw as! AXUIElement)
    }

    // Resolve the exact AX window. Never fall back to a keyboard shortcut or app quit.
    private func hoveredWindow(_ point:CGPoint)->AXUIElement? {
        let system=AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system,0.45)
        var found:AXUIElement?
        guard AXUIElementCopyElementAtPosition(system,Float(point.x),Float(point.y),&found) == .success,
              let hit=found else {return nil}
        if read(hit,kAXRoleAttribute) as? String == kAXWindowRole {return hit}
        return child(hit,kAXWindowAttribute)
    }
    private func close(_ window:AXUIElement)->String? {
        var pid:pid_t=0
        guard AXUIElementGetPid(window,&pid) == .success, pid>0,
              pid != ProcessInfo.processInfo.processIdentifier,
              read(window,kAXRoleAttribute) as? String == kAXWindowRole,
              let button=child(window,kAXCloseButtonAttribute),
              read(button,kAXEnabledAttribute) as? Bool != false else{return "이 창의 닫기 버튼을 사용할 수 없어요."}
        if let owner=child(button,kAXWindowAttribute), !CFEqual(owner,window) {return "창이 바뀌어 닫기를 취소했어요."}
        let result=AXUIElementPerformAction(button,kAXPressAction as CFString)
        if result == .success {saved.removeAll{CFEqual($0.0,window)};return nil}
        return "창 닫기 요청을 처리하지 못했어요."
    }
    // Set the exact window's minimized state. This does not require activating
    // the application, raising the window, or sending a keyboard shortcut.
    private func minimize(_ window: AXUIElement) -> String? {
        let unavailable = "이 창은 최소화할 수 없어요."
        var pid: pid_t = 0
        guard AXUIElementGetPid(window, &pid) == .success, pid > 0,
              pid != ProcessInfo.processInfo.processIdentifier,
              read(window, kAXRoleAttribute) as? String == kAXWindowRole,
              read(window, "AXFullScreen") as? Bool != true else { return unavailable }
        if read(window, kAXMinimizedAttribute) as? Bool == true { return nil }
        let result = AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue)
        if result == .success { return nil }
        // A timeout may mean the first request was already processed.
        guard result == .attributeUnsupported || result == .notImplemented || result == .illegalArgument,
              let button = child(window, kAXMinimizeButtonAttribute),
              read(button, kAXEnabledAttribute) as? Bool == true,
              let owner = child(button, kAXWindowAttribute), CFEqual(owner, window) else { return unavailable }
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success ? nil : unavailable
    }

    private func performHovered(_ action: Command, at point: CGPoint, initial: MissionControl.Hit?) -> String? {
        func perform(_ window: AXUIElement) -> String? {
            switch action {
            case .minimizeHovered: return minimize(window)
            case .closeHovered: return close(window)
            default: return "이 창에서 실행할 동작을 확인하세요."
            }
        }
        let hit = MissionControl.layout().hit(at: point)
        let changed = "창 배치가 바뀌어 동작을 취소했어요."
        if let initial, initial != hit { return changed }
        switch hit {
        case .blocked:
            return "대상 창을 구분할 수 없어요. 미리보기 안쪽에서 다시 시도하세요."
        case .preview(let id):
            guard let window = MissionControl.window(for: id) else {
                return "이 미리보기에 연결된 창을 찾지 못했어요."
            }
            guard MissionControl.layout().hit(at: point) == hit,
                  MissionControl.number(of: window) == id else { return changed }
            return perform(window)
        case .desktop:
            guard let front = NSWorkspace.shared.frontmostApplication,
                  front.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                  let window = hoveredWindow(point) else { return "커서 아래에서 창을 찾지 못했어요." }
            guard MissionControl.layout().hit(at: point) == .desktop else { return changed }
            return perform(window)
        }
    }

    func execute(_ rule:BindingRule, at cursor:CGPoint?=nil, initial:MissionControl.Hit?=nil) -> String? {
        if rule.action.targetsPointer {
            guard AXIsProcessTrusted() else { return "다른 앱을 제어하려면 권한을 허용하세요." }
            guard let point = cursor ?? CGEvent(source:nil)?.location else { return "포인터 위치를 읽지 못했어요." }
            return performHovered(rule.action, at: point, initial: initial)
        }
        guard let front=NSWorkspace.shared.frontmostApplication,front.processIdentifier != ProcessInfo.processInfo.processIdentifier else {return "다른 앱을 선택하세요."}
        if rule.action == .previous {
            guard let app=recent.first(where:{!$0.isTerminated && $0.processIdentifier != front.processIdentifier}) else {return "먼저 다른 앱을 한 번 사용해 주세요."}
            return app.activate(options:[]) ? nil:"이전 앱을 열 수 없어요."
        }
        guard AXIsProcessTrusted() else{return "다른 앱을 제어하려면 권한을 허용하세요."}
        if let (key,flags)=rule.action.preset {return send(key,flags)}
        switch rule.action {
        case .cycle: return send(50,.maskCommand)
        case .desktop: return send(126,[.maskControl,.maskSecondaryFn])
        case .expose: return send(125,[.maskControl,.maskSecondaryFn])
        case .shortcut:
            guard let key=rule.chord else {return "단축키를 먼저 지정하세요."}
            return send(key.code,CGEventFlags(rawValue:key.flags))
        case .none,.previous,.closeHovered,.minimizeHovered: return nil
        default: break
        }
        let app=AXUIElementCreateApplication(front.processIdentifier)
        AXUIElementSetMessagingTimeout(app,0.45)
        guard let raw=read(app,kAXFocusedWindowAttribute),CFGetTypeID(raw)==AXUIElementGetTypeID() else{return "이 앱에 활성 창이 없어요."}
        let win=raw as! AXUIElement
        if rule.action == .closeFocused {return close(win)}
        if rule.action == .minimize {return minimize(win)}
        if read(win,"AXFullScreen") as? Bool == true {return "전체 화면에서 나온 뒤 다시 시도하세요."}
        var pos=CGPoint.zero, size=CGSize.zero
        guard let p=read(win,kAXPositionAttribute),let z=read(win,kAXSizeAttribute),
              CFGetTypeID(p)==AXValueGetTypeID(), CFGetTypeID(z)==AXValueGetTypeID(),
              AXValueGetValue(p as! AXValue,.cgPoint,&pos),AXValueGetValue(z as! AXValue,.cgSize,&size),
              let root=NSScreen.screens.first else {return "창 위치를 읽지 못했어요."}
        let old=CGRect(origin:pos,size:size)
        let rootHeight: CGFloat = root.frame.maxY
        var screens: [CGRect] = []
        for screen in NSScreen.screens {
            let f=screen.visibleFrame
            if !f.isEmpty {
                screens.append(CGRect(x:f.minX,y:rootHeight-f.maxY,width:f.width,height:f.height))
            }
        }
        screens.sort { a,b in
            a.minX == b.minX ? a.minY < b.minY : a.minX < b.minX
        }
        func overlap(_ frame:CGRect)->CGFloat {let part=frame.intersection(old); return part.isNull ? 0:part.width*part.height}
        guard let screen=screens.indices.max(by:{overlap(screens[$0])<overlap(screens[$1])}) else{return "화면을 찾지 못했어요."}
        let bounds=screens[screen]
        let index=saved.firstIndex{ CFEqual($0.0,win) }
        var target=Self.target(rule.action,old,bounds)
        if rule.action == .previousDisplay || rule.action == .nextDisplay {
            guard screens.count>1 else {return "창을 옮길 다른 모니터가 없어요."}
            let offset=rule.action == .nextDisplay ? 1 : -1
            let next=(screen+offset+screens.count)%screens.count
            target=Self.transfer(old,from:bounds,to:screens[next])
        } else if rule.action == .restore {
            guard let index else{return "이 창에 저장한 이전 크기가 없어요."}
            target=saved[index].1
            if !screens.contains(where:{$0.intersects(target)}) {target=Self.target(.center,target,bounds)}
        }
        var newPos=target.origin, newSize=target.size
        guard let point=AXValueCreate(.cgPoint,&newPos),let dim=AXValueCreate(.cgSize,&newSize) else{return "창 영역을 계산하지 못했어요."}
        let needsResize=old.size != newSize
        if needsResize { AXUIElementSetAttributeValue(win,kAXSizeAttribute as CFString,dim) }
        let moved=AXUIElementSetAttributeValue(win,kAXPositionAttribute as CFString,point) == .success
        let resized = !needsResize || AXUIElementSetAttributeValue(win,kAXSizeAttribute as CFString,dim) == .success
        if rule.action == .restore {
            if moved && resized,let index {saved.remove(at:index)}
        } else if index==nil && (moved || resized) {
            saved.append((win,old)); if saved.count>50 {saved.removeFirst()}
        }
        return moved && resized ? nil:"이 창은 위치나 크기 조절이 제한돼요."
    }
}
