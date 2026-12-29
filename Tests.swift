import AppKit
import SwiftUI

enum Tests {
    static func run(){
        let info = Bundle.main.infoDictionary ?? [:]
        let beta = info["CFBundleIdentifier"] as? String == "local.vimtouch.editor.beta"
        precondition(Store.folder.lastPathComponent == (beta ? "VimTouch Beta" : "VimTouch"))
        precondition(Store.url.lastPathComponent == "bindings.json")
        let feed = info["SUFeedURL"] as? String
        precondition(feed == "https://github.com/kungbi/better-touch-vim/releases/latest/download/appcast.xml")
        precondition(Data(base64Encoded:info["SUPublicEDKey"] as? String ?? "")?.count == 32)
        for key in ["SUVerifyUpdateBeforeExtraction", "SURequireSignedFeed", "SURequireFeedBundleIdentifier"] {
            precondition(info[key] as? Bool == true)
        }
        for key in ["SUEnableAutomaticChecks", "SUAllowsAutomaticUpdates", "SUAllowsPackageUpdates"] {
            precondition(info[key] as? Bool == false)
        }
        precondition(info["SUScheduledCheckInterval"] as? Int == 86400)
        print("PASS update feed, signing requirements, daily opt-in and manual install")
        typealias Layout = MissionControl.Layout
        let tile = MissionControl.Tile(frame: CGRect(x:-220,y:50,width:180,height:120),number:34)
        let other = MissionControl.Tile(frame: CGRect(x:-45,y:60,width:160,height:130),number:92)
        let spaces = MissionControl.Tile(frame: CGRect(x:-350,y:0,width:800,height:55),number:nil)
        let layout = Layout.overview([tile,other,spaces])
        let center = CGPoint(x:-100,y:80)
        precondition(layout.hit(at:center) == .preview(34))
        precondition(layout.hit(at:CGPoint(x:0,y:130)) == .preview(92))
        precondition(layout.hit(at:CGPoint(x:-42,y:80)) == .blocked)
        precondition(layout.hit(at:CGPoint(x:-100,y:51)) == .blocked)
        precondition(layout.hit(at:CGPoint(x:350,y:100)) == .blocked)
        precondition(Layout.overview([]).hit(at:center) == .blocked)
        precondition(Layout.overview([.init(frame:tile.frame, number:nil)]).hit(at:center) == .blocked)
        precondition(Layout.overview([.init(frame:tile.frame, number:0)]).hit(at:center) == .blocked)
        precondition(Layout.unavailable.hit(at:center) == .blocked)
        precondition(Layout.desktop.hit(at:center) == .desktop)
        print("PASS Mission Control preview, negative origin, gaps, overlap, Spaces, missing ID and unavailable host")
        var d=Detector()
        let a=[Point(1,0.2,0.5),Point(2,0.4,0.5),Point(3,0.6,0.5)]
        func push(_ p:[Point],_ t:Double,_ button:Bool=false)->GestureID? {d.feed(p,at:t,threshold:0.15,button:button)}
        for (x,y,m) in [(0.18,0.0,Motion.right),(-0.18,0.0,.left),(0.0,0.2,.up),(0.0,-0.2,.down)] {
            d=Detector()
            let moved=a.map{Point($0.id,$0.x+x,$0.y+y)}
            precondition(push(a,1)==nil)
            precondition(push(moved,1.12)==GestureID(3,m))
            precondition(push(moved,1.22)==nil && push([],1.23)==nil)
        }
        precondition(push(a,2)==nil && push([],2.12)==GestureID(3,.tap))
        precondition(push(a,3,true)==nil && push([],3.1)==nil)
        precondition(push([a[0],a[1]],4)==nil)
        precondition(push([Point(1,0,0.5),Point(2,0.65,0.5)],4.1)==GestureID(2,.spread) && push([],4.15)==nil)
        for side in [0,1] {
            d=Detector()
            _=push([a[side]],5);_=push([a[0],a[1]],5.11);_=push([a[side]],5.2)
            precondition(push([],5.26)==GestureID(2,side==0 ? .tipRight:.tipLeft))
        }
        let bounds=CGRect(x:-1439,y:28,width:1439,height:870)
        let l=Actions.target(.left,.zero,bounds),r=Actions.target(.right,.zero,bounds)
        precondition(l.union(r)==bounds && l.maxX==r.minX)
        precondition(Actions.target(.maximize,.zero,bounds)==bounds)
        var config=Preferences()
        precondition(config.pad.mappings.isEmpty && config.mouse.mappings.isEmpty && !config.needsClickInput)
        config[.mouse].mappings["3.tap"]=BindingRule(action:.cycle)
        precondition(config[.pad].mappings.isEmpty)
        let roundtrip=try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(config))
        precondition(config==roundtrip && !config.active)
        for s in Surface.allCases {
            let ids=s.gestures.map{$0.id}
            precondition(Set(ids).count==ids.count && Set(config[s].mappings.keys).isSubset(of:Set(ids)))
        }
        config=Preferences()
        config.active=true
        config.mouse.mappings["3.click"]=BindingRule(action:.closeHovered)
        precondition(config.needsClickInput && config.needsAccess)
        for d in Surface.allCases {
            for g in d.gestures {
                let active=config.enabledRule(d,g)
                if d == .mouse && g.id=="3.click" {precondition(active?.action == .closeHovered)}
                else {precondition(active == nil)}
            }
        }
        config.mouse.mappings["3.click"]?.enabled=false
        precondition(!config.needsClickInput && !config.needsAccess)
        config.mouse.mappings.removeAll()
        print("PASS no presets, exclusive mouse registration, disabled and removed mappings")
        for device in Surface.allCases {
            let points = [Point(1,0.10,0.81)]
            let base = GestureID(1,.click)
            let corner = GestureID(1,.click,corner:.topLeft)
            var prefs = Preferences()
            prefs.active = true
            prefs[device].mappings[corner.id] = BindingRule(action:.previous,requiresOption:true)
            precondition(prefs.needsAccess && prefs.needsClickInput && !prefs.needsPressureInput)
            precondition(base.resolvingCorner(at:points) {prefs[device].candidate($0,option:false) != nil} == base)
            precondition(base.resolvingCorner(at:points) {prefs[device].candidate($0,option:true) != nil} == corner)
            prefs[device].mappings[corner.id]?.enabled = false
            precondition(!prefs.needsClickInput && !prefs.needsAccess)
        }
        print("PASS isolated profile path, Option condition and corner-only click monitoring")
        let clickData=try! JSONEncoder().encode(config)
        let clickConfig=try! JSONDecoder().decode(Preferences.self,from:clickData)
        precondition(clickConfig==config)
        print("PASS swipes, single-fire, taps, click rejection, pinch, TipTap, multi-display layout, profiles, JSON")
    }
    static func fingerGestures() {
        let swipes: [(Motion,Double,Double)] = [
            (.left,-0.2,0), (.right,0.2,0), (.up,0,0.2), (.down,0,-0.2),
            (.upLeft,-0.14,0.14), (.upRight,0.14,0.14), (.downLeft,-0.14,-0.14), (.downRight,0.14,-0.14)
        ]
        let cursor = CGPoint(x:36,y:42)
        for device in Surface.allCases {
            let store = Store(preview:true)
            store.select(device)
            for count in 1...5 {
                let points = (0..<count).map { Point($0,0.4+Double($0)*0.05,0.5) }
                for (motion,x,y) in swipes {
                    var d = Detector()
                    let gesture = GestureID(count,motion)
                    precondition(device.gestures.contains(gesture))
                    _ = d.feed(points,at:1,threshold:0.15,surface:device)
                    let moved = points.map { Point($0.id,$0.x+x,$0.y+y) }
                    precondition(d.feed(moved,at:1.1,threshold:0.15,surface:device) == gesture)
                    precondition(d.feed(moved,at:1.2,threshold:0.15,surface:device) == nil)
                    precondition(d.feed([],at:1.3,threshold:0.15,surface:device) == nil)
                }
                for motion in [Motion.tap,.hold,.click] {
                    let gesture = GestureID(count,motion)
                    store.beginFind()
                    store.process(device,points,2)
                    if motion == .click {
                        precondition(store.mouseEvent(.leftMouseDown,location:cursor,at:2.02,option:false))
                        precondition(store.mouseEvent(.leftMouseUp,location:cursor,at:2.06,option:false))
                    }
                    store.process(device,[],motion == .hold ? 2.65:2.12)
                    precondition(!store.finding && store.current == gesture && store.lastID == gesture.id)
                    precondition(store.registered.isEmpty)
                    store.assign(.previous)
                    precondition(store.rule(gesture).requiresOption == (count == 1))
                    store.assign(.none)
                }
            }
            var d = Detector()
            let extra = (0..<6).map { Point($0,0.3,0.2) }
            _ = d.feed(extra,at:5,threshold:0.15,surface:device)
            precondition(!d.eligibleForClick(at:5.05))
            precondition(d.feed([],at:5.1,threshold:0.15,surface:device) == nil)
        }
        print("PASS both devices: 1...5 fingers, eight directions, taps, holds, clicks and six-contact rejection")
    }

    static func corners() {
        let cursor = CGPoint(x:940,y:740)
        let locations: [(Corner,Double,Double)] = [
            (.topLeft,0.14,0.86), (.topRight,0.86,0.86), (.bottomLeft,0.14,0.14), (.bottomRight,0.86,0.14)
        ]
        precondition(Corner.at([Point(1,0.25,0.75)]) == .topLeft)
        precondition(Corner.at([Point(1,0.25,0.74)]) == nil && Corner.at([Point(1,0.5,0.1)]) == nil)
        precondition(Corner.at([Point(1,0.13,0.12),Point(2,0.91,0.15)]) == nil)
        for device in Surface.allCases {
            let store = Store(preview:true)
            store.select(device)
            store.config.active = true
            for count in 1...5 {
                for (corner,x,y) in locations {
                    let points = (0..<count).map { Point($0,x+Double($0)*0.016,y) }
                    let click = GestureID(count,.click,corner:corner)
                    let tap = GestureID(count,.tap,corner:corner)
                    store.beginFind()
                    store.process(device,points,1)
                    store.process(device,[],1.11)
                    precondition(store.current == tap && !store.finding)
                    store.assign(.copy)
                    store.beginFind()
                    store.process(device,points,2)
                    let secondary = !corner.left
                    precondition(store.mouseEvent(secondary ? .rightMouseDown:.leftMouseDown,location:cursor,at:2.04,option:false))
                    precondition(!store.mouseEvent(secondary ? .leftMouseUp:.rightMouseUp,location:cursor,at:2.05,option:false))
                    precondition(store.mouseEvent(secondary ? .rightMouseUp:.leftMouseUp,location:cursor,at:2.10,option:false))
                    store.process(device,[],2.16)
                    precondition(store.current == click && store.lastID == click.id && !store.finding)
                    store.assign(.previous)
                    precondition(store.config.needsClickInput && !store.rule(click).requiresOption)
                }
            }
            precondition(store.registered.count == 40)
            let data = try! JSONEncoder().encode(store.config)
            let decoded = try! JSONDecoder().decode(Preferences.self,from:data)
            precondition(decoded == store.config)
            store.search = "코너 클릭"
            precondition(store.matches.count == 20)
            store.search = "다섯 손가락 모서리 탭"
            precondition(store.matches.count == 4)
            store.search = "좌상단 클릭"
            precondition(store.matches.count == 5)
            store.search = ""
            let center = [Point(1,0.5,0.5)], edge = [Point(1,0.1,0.85)]
            let specific = GestureID(1,.click,corner:.topLeft)
            store.process(device,center,3)
            precondition(!store.mouseEvent(.leftMouseDown,location:cursor,at:3.04,option:false))
            store.process(device,[],3.12)
            store.change(GestureID(1,.click),BindingRule(action:.save))
            store.change(GestureID(1,.tap),BindingRule(action:.paste))
            for enabled in [true,false] {
                store.change(specific,BindingRule(action:.previous,enabled:enabled))
                store.change(GestureID(1,.tap,corner:.topLeft),BindingRule(action:.copy,enabled:enabled))
                store.process(device,center,4)
                store.process(device,edge,4.12)
                // Moving the pointer into the corner must not latch an unassigned swipe.
                precondition(!store.mouseEvent(.leftMouseDown,location:cursor,at:4.14,option:false))
                precondition(!store.mouseEvent(.leftMouseUp,location:cursor,at:4.20,option:false))
                store.process(device,[],4.23)
                precondition(store.lastID == (enabled ? specific.id:"1.click"))
                store.process(device,edge,5)
                store.process(device,[],5.1)
                precondition(store.lastID == (enabled ? "1.tap.topLeft":"1.tap"))
            }
            store.process(device,center,6)
            precondition(!store.mouseEvent(.rightMouseDown,location:cursor,at:6.05,option:false))
            precondition(store.pendingClick == nil)
            store.process(device,[],6.13)
        }
        print("PASS corners: normalized center, primary/secondary pairing, discovery, search, priority, fallback and JSON")
    }

    static func clicks(){
        let p=CGPoint(x:80,y:55)
        let fingers=[Point(1,0.25,0.54),Point(2,0.48,0.54),Point(3,0.72,0.54)]
        for s in Surface.allCases {
            let store=Store(preview:true)
            store.select(s)
            precondition(store.registered.isEmpty)
            store.process(s,fingers,0.01)
            precondition(!store.mouseEvent(.leftMouseDown,location:p,at:0.04,option:false))
            store.process(s,[],0.06)
            store.choose(GestureID(3,.click));store.assign(.closeHovered)
            store.choose(GestureID(3,.tap));store.assign(.previous)
            let pointer:(CGEventType,Double,CGPoint)->Bool={kind,time,point in
                store.mouseEvent(kind,location:point,at:time,option:false)
            }
            precondition(!pointer(.leftMouseDown,0,p))
            precondition(!pointer(.leftMouseUp,0.05,p))
            store.process(s,Array(fingers.prefix(2)),0.1)
            precondition(!pointer(.leftMouseDown,0.15,p))
            store.process(s,[],0.6)
            store.beginFind()
            store.process(s,fingers,1.0)
            precondition(pointer(.leftMouseDown,1.04,p))
            precondition(pointer(.leftMouseUp,1.12,p))
            store.process(s,[],1.17)
            precondition(!store.finding && store.lastID=="3.click" && store.current==GestureID(3,.click))
            precondition(store.rule(store.current).action == .closeHovered)
            store.assign(.closeFocused)
            precondition(store.rule(store.current).action == .closeFocused)
            store.undo()
            precondition(store.rule(store.current).action == .closeHovered)
            store.process(s,fingers,2.0);store.process(s,[],2.12)
            precondition(store.lastID=="3.tap" && store.rule(GestureID(3,.tap)).action == .previous)
            store.lastID=nil
            store.process(s,fingers,3.0)
            precondition(pointer(.leftMouseDown,3.01,p))
            precondition(pointer(.leftMouseDragged,3.06,CGPoint(x:124,y:59)))
            precondition(pointer(.leftMouseUp,3.14,p))
            store.process(s,[],3.19)
            precondition(store.lastID==nil)
            store.process(s,fingers,4.0)
            precondition(pointer(.leftMouseDown,4.02,p))
            precondition(pointer(.leftMouseUp,5.0,p))
            store.process(s,[],5.03)
            precondition(store.lastID==nil)
            store.process(s,fingers,6.0)
            precondition(!pointer(.leftMouseDown,6.5,p))
            store.process(s,[],6.7)
            store.process(s,fingers,7.0)
            store.process(s == .pad ? .mouse:.pad,fingers,7.02)
            precondition(!pointer(.leftMouseDown,7.04,p))
        }
        print("PASS both devices: physical click vs tap, no duplicate, close target, undo, drag/hold/stale/ambiguous rejection")
    }
    static func forceClicks(){
        let p=CGPoint(x:100,y:90)
        let three=GestureID(3,.click)
        for count in 1...5 {
            let g=GestureID(count,.forceClick)
            precondition(Surface.pad.gestures.contains(g) && !Surface.mouse.gestures.contains(g))
            let fingers=(0..<count).map {Point($0,0.13+Double($0)*0.19,0.40)}
            let store=Store(preview:true)
            store.config.active=true
            store.trusted=true
            func down(_ t:Double, _ expect:Bool){
                store.lastID=nil
                store.process(.pad,fingers,t)
                precondition(store.mouseEvent(.leftMouseDown,location:p,at:t+0.02,option:false)==expect)
            }
            func up(_ t:Double,_ expect:Bool){
                precondition(store.mouseEvent(.leftMouseUp,location:p,at:t,option:false)==expect)
                store.process(.pad,[],t+0.01)
            }
            store.beginFind()
            down(1,true)
            precondition(store.pressureStage(2,at:1.10))
            up(1.23,true)
            precondition(store.current==g && store.registered.isEmpty && !store.finding)
            store.assign(.minimizeHovered)
            precondition(store.config.needsClickInput && store.config.needsPressureInput && store.config.needsAccess)
            precondition(store.config.enabledRule(.pad,g)?.action == .minimizeHovered)
            let roundtrip=try! JSONDecoder().decode(Preferences.self,from:JSONEncoder().encode(store.config))
            precondition(roundtrip==store.config && roundtrip.mouse.mappings.isEmpty)
            down(2,false)
            if count == 3 {
                let click=store.pendingClick!
                precondition(click.delivery(hit:nil,moved:false,released:false) == .wait)
                precondition(click.delivery(hit:.preview(34),moved:false,released:true) == .forward)
                precondition(click.delivery(hit:.preview(34),moved:true,released:false) == .forward)
            }
            precondition(!store.pressureStage(1,at:2.05))
            up(2.19,false)
            precondition(store.lastID==nil)
            down(3,false)
            precondition(store.pressureStage(2,at:3.08) && store.pressureStage(2,at:3.09))
            if count == 3 {
                let click=store.pendingClick!
                precondition(click.delivery(hit:.preview(34),moved:false,released:false) == .wait)
                precondition(click.delivery(hit:.preview(34),moved:false,released:true) == .consume)
                precondition(click.delivery(hit:nil,moved:false,released:true) == .consume)
                precondition(click.delivery(hit:.desktop,moved:false,released:true) == .forward)
                precondition(click.delivery(hit:.blocked,moved:false,released:true) == .forward)
                precondition(click.delivery(hit:.preview(34),moved:true,released:true) == .forward)
            }
            precondition(!store.pressureStage(1,at:3.11) && !store.pressureStage(0,at:3.22))
            precondition(store.lastID==nil)
            up(3.24,false)
            precondition(store.lastID==g.id)
            precondition(!store.pressureStage(2,at:3.28))
            down(4,false)
            up(5.05,false)
            precondition(store.lastID==nil)
            down(6,false)
            precondition(store.pressureStage(2,at:6.10))
            precondition(!store.mouseEvent(.leftMouseDragged,location:CGPoint(x:120,y:90),at:6.11,option:false))
            up(6.30,false)
            precondition(store.lastID==nil)
            if count == 3 {
                store.choose(three);store.assign(.closeHovered)
                down(7,true)
                precondition(store.pressureStage(2,at:7.10))
                up(7.26,true)
                precondition(store.lastID==g.id && store.message.contains("최소화"))
                down(8,true)
                precondition(!store.pressureStage(1,at:8.10))
                up(8.16,true)
                precondition(store.lastID==three.id && store.message.contains("닫기"))
                down(9,true)
                precondition(store.pressureStage(2,at:9.10))
                store.change(g,BindingRule())
                up(9.30,true)
                precondition(store.lastID==nil)
                store.select(.mouse)
                store.choose(three);store.assign(.closeHovered)
                store.process(.mouse,fingers,10)
                precondition(store.mouseEvent(.leftMouseDown,location:p,at:10.02,option:false))
                precondition(!store.pressureStage(2,at:10.07))
                precondition(store.mouseEvent(.leftMouseUp,location:p,at:10.20,option:false))
                precondition(store.lastID==three.id)
            }
        }
        print("PASS Force Click (1...5), discovery, pressure-only passthrough, hold, drag, single dispatch, mouse isolation")
    }
    static func groupedLibrary() {
        let store = Store(preview:true)
        for s in Surface.allCases {
            store.select(s)
            let counts = [1,2,3,4,5]
            precondition(store.groups.isEmpty && store.addGroups.map(\.count) == counts)
            store.showAll(true)
            precondition(store.groups.map(\.count) == counts)
            precondition(store.groups.flatMap(\.gestures) == s.gestures)
            precondition(store.groups.map { $0.gestures.count } == (s == .pad ? [20,26,22,22,22] : [19,21,19,19,19]))
            precondition(store.groups.filter { store.isExpanded($0.count) }.map(\.count) == [store.current.count])
            let same = store.config
            store.choose(GestureID(2,.tipRight))
            store.move(1)
            precondition(store.current == GestureID(3,.click) && store.isExpanded(3))
            store.toggleGroup(3)
            precondition(!store.isExpanded(3))
            store.search = "3손가락 쓸기"
            precondition(store.groups.map(\.count) == [3] && store.isExpanded(3) && store.matches.count == 8)
            store.search = "세 손가락 쓸기"
            precondition(store.matches.count == 8 && store.current == GestureID(3,.left))
            store.search = "2손가락 팁탭"
            precondition(store.matches == [GestureID(2,.tipLeft), GestureID(2,.tipRight)])
            store.search = ""
            precondition(store.isExpanded(2))
            if store.isExpanded(3) { store.toggleGroup(3) }
            store.reveal(s, GestureID(3,.click))
            precondition(store.isExpanded(3) && store.config == same)
            store.assign(.closeHovered)
            store.choose(GestureID(3,.down))
            store.assign(.minimizeHovered)
            store.showAll(false)
            precondition(store.groups.count == 1 && store.groups[0].gestures.map(\.motion) == [.click,.down])
            precondition(store.addGroups.flatMap(\.gestures) == s.gestures.filter { !store.registered.contains($0) })
            let registered = store.config
            store.toggleGroup(3)
            precondition(!store.isExpanded(3) && store.config == registered)
            store.showAll(true)
            precondition(store.isExpanded(3))
            store.showAll(false)
            store.move(-1)
            precondition(store.isExpanded(3) && store.current.motion == .click)
            store.assign(.none)
            precondition(store.registered == [GestureID(3,.down)])
            store.undo()
            precondition(store.config == registered && store.isExpanded(3))
        }
        print("PASS finger groups, add menu, disclosure, search, keyboard traversal and unchanged bindings")
    }
    static func render(){
        fingerGestures()
        corners()
        groupedLibrary()
        clicks()
        forceClicks()
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let store=Store(preview:true)
        store.trusted=true
        precondition(store.matches.isEmpty)
        store.search="오른쪽"
        precondition(store.matches.contains(GestureID(2,.right)))
        store.search="";store.showAll(true)
        precondition(store.matches.count == 112 && Surface.mouse.gestures.count==97)
        store.search="force click"
        precondition(store.matches.count==5)
        store.search=""
        store.choose(GestureID(2,.tap));store.assign(.center)
        precondition(store.registered.count==1)
        store.assign(.none)
        precondition(store.registered.isEmpty)
        store.undo()
        precondition(store.rule(store.current).action == .center)
        store.restoreDefaults()
        store.previous=nil;store.showAll(false)
        precondition(store.registered.isEmpty && !store.allGestures)
        store.message="편집기에서는 손짓을 시험할 수 있어요."
        print("PASS search, register, remove, undo and reset")
        let host=NSHostingView(rootView:MainScreen(store:store))
        let frame=NSRect(x:0,y:0,width:1110,height:728)
        let window=NSWindow(contentRect:frame,styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView=host
        host.frame=frame;host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until:Date().addingTimeInterval(0.25))
        guard let bitmap=host.bitmapImageRepForCachingDisplay(in:host.bounds) else{fatalError("render failed")}
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/editor.png"))
        store.select(.mouse)
        store.choose(GestureID(3,.click))
        store.assign(.closeHovered)
        store.showAll(false)
        store.config.active=true
        store.clickReady=true
        precondition(store.matches.count==1 && store.config.pad.mappings.isEmpty)
        RunLoop.current.run(until:Date().addingTimeInterval(0.20))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/click.png"))
        let down = GestureID(3,.down)
        store.choose(down)
        store.assign(.minimizeHovered)
        store.showAll(false)
        precondition(store.registered.count == 2 && store.config.pad.mappings.isEmpty)
        precondition(store.config.enabledRule(.mouse,down)?.action == .minimizeHovered)
        precondition(store.config.enabledRule(.mouse,down)?.chord == nil)
        precondition(store.config.enabledRule(.mouse,GestureID(3,.click))?.action == .closeHovered)
        precondition(Command.minimizeHovered.targetsPointer && !Command.minimize.targetsPointer)
        let beforeTheme = store.config
        precondition(Ink(beforeTheme.theme).theme == .dracula)
        for choice in EditorTheme.allCases {
            store.config.theme=choice.rawValue
            precondition(Ink(store.config.theme).theme == choice)
            precondition(store.config.mouse == beforeTheme.mouse && store.config.pad == beforeTheme.pad)
            precondition(store.config.active == beforeTheme.active)
        }
        precondition(EditorTheme(rawValue:0) == .vim && EditorTheme(rawValue:3) == .amber)
        store.config.theme=beforeTheme.theme
        print("PASS Dracula and four legacy palettes preserve gesture assignments")
        let configCopy = try! JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(store.config))
        precondition(configCopy == store.config)
        let stroke = [Point(1,0.23,0.7), Point(2,0.46,0.7), Point(3,0.69,0.7)]
        store.process(.mouse,stroke,20)
        store.process(.mouse,stroke.map{Point($0.id,$0.x,0.43)},20.14)
        store.process(.mouse,[],20.2)
        precondition(store.lastID == down.id && store.message.contains(Command.minimizeHovered.name))
        RunLoop.current.run(until:Date().addingTimeInterval(0.20))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/minimize.png"))
        store.showAll(true)
        RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/groups.png"))
        store.showAll(false)
        store.undo()
        store.showAll(false)
        precondition(store.registered.count == 1 && store.current == GestureID(3,.click))
        print("PASS mouse swipe down, minimize hovered and close hovered, serialization, undo")
        store.clickReady=false
        store.trusted=false
        precondition(store.blockedByPermission)
        store.assign(.center)
        precondition(store.rule(store.current).action == .center)
        store.undo()
        precondition(store.rule(store.current).action == .closeHovered)
        store.showAll(true)
        store.move(1)
        precondition(store.current==GestureID(3,.tap))
        store.showAll(false)
        precondition(store.current==GestureID(3,.click))
        RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/mouse.png"))
        store.beginFind()
        precondition(store.finding)
        store.process(.pad,[Point(1,0.30,0.30),Point(2,0.50,0.30)],10)
        store.process(.pad,[Point(1,0.30,0.52),Point(2,0.50,0.52)],10.12)
        store.process(.pad,[],10.17)
        precondition(!store.finding && store.surface == .pad && store.current == GestureID(2,.up) && store.allGestures)
        store.reveal(.pad,GestureID(3,.forceClick))
        store.trusted=true
        store.clickReady=true
        store.message="포스 클릭  ·  원하는 손가락 수를 고른 뒤 동작을 연결하세요."
        RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/pad-groups.png"))
        store.search="포스 클릭"
        precondition(store.matches.count == 5 && store.registered.isEmpty)
        RunLoop.current.run(until:Date().addingTimeInterval(0.25))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/force.png"))
        store.reveal(.mouse,GestureID(1,.click,corner:.topRight))
        store.search="코너 클릭"
        store.message="기기 표면의 모서리를 클릭해 보세요."
        RunLoop.current.run(until:Date().addingTimeInterval(0.25))
        host.layoutSubtreeIfNeeded()
        host.cacheDisplay(in:host.bounds,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/corner.png"))
        store.reveal(.pad,GestureID(5,.tap,corner:.bottomLeft))
        let small=NSRect(x:0,y:0,width:916,height:620)
        window.setContentSize(small.size)
        host.frame=small
        RunLoop.current.run(until:Date().addingTimeInterval(0.2))
        host.layoutSubtreeIfNeeded()
        if let snap=host.bitmapImageRepForCachingDisplay(in:host.bounds) {
            host.cacheDisplay(in:host.bounds,to:snap)
            try! snap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/small.png"))
        }
        print("PASS editor assign, undo, navigation, device switch, gesture finder")
        let settingsHost=NSHostingView(rootView:SettingsPanel(store:store))
        let panel=NSWindow(contentRect:NSRect(origin:.zero,size:settingsHost.fittingSize),styleMask:[.borderless],backing:.buffered,defer:false)
        panel.contentView=settingsHost
        settingsHost.layoutSubtreeIfNeeded()
        RunLoop.current.run(until:Date().addingTimeInterval(0.15))
        if let snap=settingsHost.bitmapImageRepForCachingDisplay(in:settingsHost.bounds) {
            settingsHost.cacheDisplay(in:settingsHost.bounds,to:snap)
            try! snap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/themes.png"))
        }
        try! GestureIcon.writeIconSet()
        for size in [16,32,64,128,256,512,1024] {
            let image = GestureIcon.bitmap(pixels:size)
            precondition(image.pixelsWide == size && image.pixelsHigh == size)
            precondition(image.colorAt(x:0,y:0)?.alphaComponent == 0)
            precondition(image.colorAt(x:size/2,y:size/2)?.alphaComponent == 1)
        }
        let menuIcon=GestureIcon.menuBar
        precondition(menuIcon.isTemplate && menuIcon.size == NSSize(width:19,height:18))
        for scale in [1, 2] {
            let width = 19 * scale, height = 18 * scale
            let rep = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:width, pixelsHigh:height,
                bitsPerSample:8, samplesPerPixel:4, hasAlpha:true, isPlanar:false,
                colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
            NSGraphicsContext.saveGraphicsState()
            let context = NSGraphicsContext(bitmapImageRep:rep)!
            NSGraphicsContext.current = context
            context.cgContext.scaleBy(x:CGFloat(scale), y:CGFloat(scale))
            menuIcon.draw(at:.zero, from:.zero, operation:.copy, fraction:1)
            context.flushGraphics()
            NSGraphicsContext.restoreGraphicsState()
            func alpha(_ x:Double, _ y:Double) -> CGFloat {
                rep.colorAt(x:Int(x*Double(scale)), y:Int(y*Double(scale)))!.alphaComponent
            }
            precondition(alpha(0,0) == 0 && alpha(11,10) > 0.95)
            precondition(alpha(12.5,6.5) < 0.2) // wheel cutout
            precondition(alpha(1.5,4.5) > 0.5 && alpha(4.5,4.5) > 0.5) // swipe marks
        }
        print("PASS theme preview, gesture icon resolutions and template menu symbol")
    }
}
