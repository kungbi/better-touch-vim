import AppKit
import ApplicationServices

// The contact stream tells us the device and finger count. Only a real primary
// button event can begin a click. Keep the matching down/up pair together.
struct CapturedClick {
    let device:Surface
    let origin:CGPoint
    let time:Double
    let count:Int
    let normal:BindingRule?
    let force:BindingRule?
    let testing:Bool
    let discovery:Bool
    let preview:Bool
    // A force-only binding must leave ordinary clicks, selection and drags usable.
    var consumesButton:Bool {normal != nil || (discovery && count == 3)}
    var deep=false
    var gesture:GestureID {GestureID(count,deep ? .forceClick:.click)}
    var rule:BindingRule? {deep ? force:normal}
    var overviewPress: MissionControl.Press?
    var dragged=false

    func stationary(_ point:CGPoint)->Bool {hypot(point.x-origin.x,point.y-origin.y)<=7}
    func completed(_ point:CGPoint, at now:Double)->Bool {
        !dragged && stationary(point) && (0...(deep ? 1.8:0.62)).contains(now-time)
    }
    static func source(_ detectors:[Detector],at now:Double)->Surface? {
        let active=Surface.allCases.filter{
            let d=detectors[$0.rawValue]
            return d.downCount>0 && now-d.last<=0.14
        }
        guard active.count==1,let device=active.first,detectors[device.rawValue].eligibleForClick(at:now) else{return nil}
        guard device == .pad || detectors[device.rawValue].downCount == 3 else {return nil}
        return device
    }
}

final class ClickInput {
    weak var store:Store?
    private var port:CFMachPort?
    private var source:CFRunLoopSource?
    private var local:Any?
    var installed:Bool {
        guard let port else{return false}
        return CFMachPortIsValid(port) && CGEvent.tapIsEnabled(tap:port)
    }

    func start(_ store:Store){
        self.store=store
        // Editor-only testing works before Accessibility has been granted.
        local=NSEvent.addLocalMonitorForEvents(matching:[.leftMouseDown,.leftMouseUp,.leftMouseDragged,.pressure]){[weak self] e in
            guard let self,!self.installed,NSApp.isActive else{return e}
            if e.type == .pressure {
                let now=Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW))*1e-9
                return self.store?.pressureStage(e.stage,at:now) == true ? nil:e
            }
            guard let event=e.cgEvent else{return e}
            return self.consume(event) ? nil:e
        }
        refresh()
    }
    func refresh(){
        guard let store,store.config.needsClickInput,store.trusted else {
            if port != nil {detach()}
            return
        }
        if let existing=port,CFMachPortIsValid(existing) {
            if !CGEvent.tapIsEnabled(tap:existing) {CGEvent.tapEnable(tap:existing,enable:true)}
            if installed {return}
        }
        detach()
        let types:[CGEventType]=[.leftMouseDown,.leftMouseUp,.leftMouseDragged]
        let buttons=types.reduce(CGEventMask(0)) { $0 | (CGEventMask(1) << $1.rawValue) }
        // The session tap wraps pressure notifications in a gesture event (29)
        // on macOS 27. AppKit decodes its subtype as pressure (34).
        let mask=buttons | CGEventMask(NSEvent.EventTypeMask.gesture.rawValue | NSEvent.EventTypeMask.pressure.rawValue)
        let info=Unmanaged.passUnretained(self).toOpaque()
        guard let tap=CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,options:.defaultTap,
            eventsOfInterest:mask,callback:{_,kind,event,ref in
                guard let ref else{return Unmanaged.passUnretained(event)}
                let input=Unmanaged<ClickInput>.fromOpaque(ref).takeUnretainedValue()
                if kind == .tapDisabledByTimeout || kind == .tapDisabledByUserInput {
                    input.store?.pendingClick=nil
                    if let port=input.port {CGEvent.tapEnable(tap:port,enable:true)}
                    return Unmanaged.passUnretained(event)
                }
                return input.consume(event) ? nil:Unmanaged.passUnretained(event)
            },userInfo:info),
              let runSource=CFMachPortCreateRunLoopSource(kCFAllocatorDefault,tap,0) else {
            if store.clickReady {store.clickReady=false}
            return
        }
        port=tap;source=runSource
        CFRunLoopAddSource(CFRunLoopGetMain(),runSource,.commonModes)
        CGEvent.tapEnable(tap:tap,enable:true)
    }
    private func consume(_ event:CGEvent)->Bool {
        guard let store else {return false}
        let now=Double(clock_gettime_nsec_np(CLOCK_UPTIME_RAW))*1e-9
        let kind=UInt(event.type.rawValue)
        if kind == NSEvent.EventType.gesture.rawValue || kind == NSEvent.EventType.pressure.rawValue {
            guard store.pendingClick?.device == .pad,
                  let pressure=NSEvent(cgEvent:event),pressure.type == .pressure else {return false}
            return store.pressureStage(pressure.stage,at:now)
        }
        return store.mouseEvent(event.type,location:event.location,at:now,option:event.flags.contains(.maskAlternate))
    }
    private func detach(){
        if let source {CFRunLoopRemoveSource(CFRunLoopGetMain(),source,.commonModes)}
        if let port {CFMachPortInvalidate(port)}
        port=nil;source=nil;store?.pendingClick=nil
    }
    func stop(){
        detach()
        if let local {NSEvent.removeMonitor(local)}
        local=nil;store=nil
    }
}
