import SwiftUI

private enum ActionPage: String, CaseIterable {
    case windows = "창 관리", layout = "화면 분할", navigation = "탭·이동", tools = "편집·도구"

    var sections: [(title:String, items:[Command])] {
        switch self {
        case .windows:
            return [("창 배치", [.left,.right,.top,.bottom,.maximize,.restore,.center,.fullScreen]),
                    ("최소화", [.minimizeHovered,.minimize]),
                    ("닫기", [.closeHovered,.closeFocused]),
                    ("앱과 창 전환", [.previous,.cycle,.desktop,.expose])]
        case .layout:
            return [("모서리 ¼", [.topLeft,.topRight,.bottomLeft,.bottomRight]),
                    ("세로 ⅓", [.leftThird,.centerThird,.rightThird]),
                    ("세로 ⅔", [.leftTwoThirds,.rightTwoThirds]),
                    ("다른 모니터로 창 이동", [.previousDisplay,.nextDisplay])]
        case .navigation:
            return [("탭", [.previousTab,.nextTab,.newTab,.reopenTab]),
                    ("웹 탐색", [.goBack,.goForward,.reload,.addressBar]),
                    ("데스크탑과 앱", [.spaceLeft,.spaceRight,.hideApp])]
        case .tools:
            return [("편집", [.copy,.paste,.cut,.selectAll,.undo,.redo,.find,.save]),
                    ("시스템 도구", [.spotlight,.captureRegion,.captureTools,.emoji])]
        }
    }

    static func containing(_ action:Command) -> ActionPage? {
        allCases.first { page in page.sections.contains { $0.items.contains(action) } }
    }
}

extension Command {
    var compact:String {
        switch self {
        case .previous:return "직전 앱"
        case .desktop:return "모든 창"
        case .cycle:return "다음 창"
        case .expose:return "현재 앱 창"
        case .center:return "가운데"
        case .maximize:return "최대화"
        default:return name
        }
    }
}
struct WindowPreview:View {
    @Environment(\.ink) private var ink
    let action:Command
    let tint:Color
    var body:some View {
        Canvas {ctx,size in
            let w=size.width,h=size.height
            let bounds=CGRect(origin:.zero,size:size)
            ctx.fill(Path(bounds),with:.linearGradient(Gradient(colors:ink.dracula ? [ink.surface,Color(rgb:0x7755A5),ink.pink]:[Color(rgb:0x303261),Color(rgb:0x7277bc),Color(rgb:0xe6a1a3)]),startPoint:.zero,endPoint:CGPoint(x:w*0.38,y:h)))
            for i in 0..<28 {
                let x=CGFloat((i*37+11)%103)/103*w, y=CGFloat((i*53+15)%43)/100*h
                let d:CGFloat=i%3 == 0 ? 1.3:0.75
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(0.7)))
            }
            let sun=CGRect(x:w*0.73,y:h*0.24,width:h*0.19,height:h*0.19)
            ctx.fill(Path(ellipseIn:sun),with:.color(ink.yellow))
            for i in 0..<3 {
                var p=Path()
                let depth=CGFloat(i)
                p.move(to:CGPoint(x:0,y:h))
                for j in 0...70 {
                    let x=CGFloat(j)/70
                    let wave:CGFloat=0.11*sin(x*6.7+depth*1.8)
                    let ripple:CGFloat=0.026*cos(x*19.0+depth)
                    let y:CGFloat=0.52+depth*0.145+wave+ripple
                    p.addLine(to:CGPoint(x:x*w,y:y*h))
                }
                p.addLine(to:CGPoint(x:w,y:h));p.closeSubpath()
                ctx.fill(p,with:.color([Color(rgb:0x51568c),Color(rgb:0x333e6c),Color(rgb:0x222946)][i]))
            }
            func pane(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ active:Bool=true){
                let r=CGRect(x:x*w,y:y*h,width:width*w,height:height*h)
                let frame=Path(roundedRect:r,cornerRadius:3.5)
                ctx.fill(frame,with:.color(active ? tint.opacity(0.8):ink.surface.opacity(0.84)))
                ctx.stroke(frame,with:.color(active ? .white.opacity(0.93):ink.muted),lineWidth:1)
                for i in 0...2 {
                    ctx.fill(Path(ellipseIn:CGRect(x:r.minX+4+CGFloat(i)*3.6,y:r.minY+3.6,width:1.9,height:1.9)),with:.color(active ? ink.bg.opacity(0.75):ink.muted))
                }
            }
            switch action {
            case .left,.right,.top,.bottom,.maximize,.topLeft,.topRight,.bottomLeft,.bottomRight,
                 .leftThird,.centerThird,.rightThird,.leftTwoThirds,.rightTwoThirds:
                let tile=Actions.target(action,.zero,CGRect(x:0,y:0,width:120,height:120))
                pane(0.04+tile.minX*0.008,0.07+tile.minY*0.0077,tile.width*0.008-0.04,tile.height*0.0077-0.064)
            case .previousDisplay,.nextDisplay:
                pane(0.04,0.23,0.4,0.54,action == .previousDisplay)
                pane(0.56,0.23,0.4,0.54,action == .nextDisplay)
                ctx.draw(Image(systemName:action == .previousDisplay ? "arrow.left":"arrow.right"),at:CGPoint(x:w/2,y:h/2))
            case .center:pane(0.22,0.21,0.56,0.58)
            case .minimize,.minimizeHovered:
                pane(0.10,0.12,0.58,0.54,false)
                let dot=CGRect(x:w*0.10+7,y:h*0.12+2,width:8,height:8)
                ctx.fill(Path(ellipseIn:dot),with:.color(ink.orange))
                ctx.draw(Image(systemName:action == .minimizeHovered ? "cursorarrow":"minus.circle"),at:CGPoint(x:w*0.40,y:h*0.42))
                ctx.draw(Image(systemName:"arrow.down.right"),at:CGPoint(x:w*0.78,y:h*0.60))
                pane(0.62,0.80,0.30,0.14)
            case .restore:pane(0.12,0.15,0.51,0.58)
            case .expose,.desktop:
                pane(0.05,0.08,0.41,0.35);pane(0.53,0.12,0.41,0.42,false)
                pane(0.12,0.51,0.35,0.38,false);pane(0.58,0.62,0.32,0.3)
            case .previous,.cycle:pane(0.34,0.12,0.55,0.54,false);pane(0.12,0.32,0.54,0.54)
            case .closeHovered,.closeFocused:
                pane(0.17,0.17,0.66,0.66,false)
                let dot=CGRect(x:w*0.17+2,y:h*0.17+2,width:8,height:8)
                ctx.fill(Path(ellipseIn:dot),with:.color(ink.red))
                ctx.draw(Image(systemName:action == .closeHovered ? "cursorarrow":"xmark.circle"),at:CGPoint(x:w/2,y:h/2))
            case .none:break
            default:
                let center=CGPoint(x:w/2,y:h/2)
                ctx.fill(Path(ellipseIn:CGRect(x:center.x-20,y:center.y-20,width:40,height:40)),with:.color(ink.surface.opacity(0.9)))
                var symbol=ctx.resolve(Image(systemName:action.icon))
                symbol.shading = .color(tint)
                ctx.draw(symbol,at:center)
            }
        }.clipShape(RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).stroke(Color.white.opacity(0.26),lineWidth:1))
        .shadow(color:.black.opacity(0.28),radius:6,y:3)
        .accessibilityHidden(true)
    }
}

struct ActionBrowser:View {
    @Environment(\.ink) private var ink
    @ObservedObject var store:Store
    var compact:Bool
    @State private var page:ActionPage = .windows
    var b:BindingRule { store.rule(store.current) }
    var body:some View {
        VStack(spacing:0){
            HStack(spacing:6){
                Text("실행할 동작").font(.system(size:17,weight:.bold))
                Spacer()
                Button {store.undo()} label:{Label("되돌리기",systemImage:"arrow.uturn.backward").font(.system(size:12))}
                    .buttonStyle(ToolButton()).disabled(store.previous==nil).opacity(store.previous == nil ? 0.48:1).help("마지막 변경 되돌리기  ⌘Z")
                Button {store.assign(.none)} label:{Image(systemName:"trash").font(.system(size:13))}
                    .buttonStyle(ToolButton()).disabled(!b.ready).opacity(b.ready ? 1:0.45).accessibilityLabel("연결 해제").help("이 제스처의 연결 해제")
            }.padding(.horizontal,19).frame(height:51)
            VStack(spacing:compact ? 8:12) {
                summary
                Picker("동작 분류",selection:$page) {
                    ForEach(ActionPage.allCases,id:\.self) { tab in Text(tab.rawValue).tag(tab) }
                }.pickerStyle(.segmented).labelsHidden()
            }.frame(maxWidth:610).padding(.horizontal,20).padding(.bottom,10)
            ScrollView {
                VStack(alignment:.leading,spacing:compact ? 10:13){
                    ForEach(page.sections, id:\.title) { section in
                        if section.items.first == .minimizeHovered {
                            windowActions(section.items,tint:ink.orange)
                        } else if section.items.first == .closeHovered {
                            windowActions(section.items,tint:ink.pink)
                        } else {
                            group(section.title,section.items,page == .windows || page == .layout ? ink.accent:ink.blue)
                        }
                    }
                }.frame(maxWidth:610).padding(.horizontal,20).padding(.vertical,4).frame(maxWidth:.infinity)
            }.id(page)
            shortcut.frame(maxWidth:610).padding(.horizontal,20).padding(.vertical,compact ? 8:12)
        }.background(ink.bg)
        .onChange(of:[store.surface.file,store.current.id,b.action.id],initial:true) { _,_ in
            if let selected=ActionPage.containing(b.action) { page=selected }
        }
    }
    var summary:some View {
        HStack(spacing:16){
            WindowPreview(action:b.action,tint:ink.accent).frame(width:compact ? 94:112,height:compact ? 63:75)
            VStack(alignment:.leading,spacing:5) {
                HStack(spacing:5){
                    Text(store.current.title).foregroundStyle(ink.dracula ? ink.blue:ink.muted)
                    if !b.enabled && b.ready {Text("꺼짐").foregroundStyle(ink.orange)}
                }.font(.system(size:12,weight:.medium))
                Text(b.ready ? b.title : "동작을 선택하세요").font(.system(size:19,weight:.bold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(b.action.detail).font(.system(size:12)).foregroundStyle(ink.muted).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(compact ? 11:15).frame(minHeight:compact ? 85:108)
        .background(LinearGradient(colors:[ink.header,ink.raised],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:13))
        .overlay(RoundedRectangle(cornerRadius:13).stroke(ink.line))
    }
    func group(_ title:String,_ items:[Command],_ color:Color)->some View {
        VStack(alignment:.leading,spacing:compact ? 7:10){
            Text(title).font(.system(size:13,weight:.semibold)).foregroundStyle(ink.muted)
            ForEach(Array(stride(from:0,to:items.count,by:4)),id:\.self){ start in
                actionRow(Array(items.dropFirst(start).prefix(4)),color)
            }
        }
    }
    func actionRow(_ items:[Command],_ color:Color)->some View {
        HStack(spacing:9) {
            ForEach(items){command in
                let selected=b.action==command
                Button {store.assign(command)} label:{
                    VStack(spacing:compact ? 5:8){
                        actionIcon(command,tint:selected ? ink.accent:color).frame(height:23)
                        Text(command.compact).font(.system(size:12,weight:.medium)).lineLimit(1).minimumScaleFactor(0.85)
                            .foregroundStyle(selected ? ink.accent:ink.text)
                    }.frame(maxWidth:.infinity,minHeight:compact ? 58:68)
                        .overlay(alignment:.topTrailing){
                            if selected {
                                Image(systemName:"checkmark.circle.fill").foregroundStyle(ink.accent)
                                    .font(.system(size:12)).padding(6)
                            }
                        }
                }.buttonStyle(ChipButton(tint:selected ? ink.accent:color,selected:selected,radius:10))
                    .help(command.detail).accessibilityLabel(command.name).accessibilityValue(selected ? "선택됨":"")
            }
        }
    }
    @ViewBuilder private func actionIcon(_ command:Command,tint:Color)->some View {
        if page == .layout && command != .previousDisplay && command != .nextDisplay {
            Canvas { context, size in
                let frame=CGRect(origin:.zero,size:size).insetBy(dx:1,dy:1)
                let tile=Actions.target(command,.zero,frame).insetBy(dx:1.5,dy:1.5)
                context.stroke(Path(roundedRect:frame,cornerRadius:3),with:.color(tint.opacity(0.7)),lineWidth:1.5)
                context.fill(Path(roundedRect:tile,cornerRadius:1.5),with:.color(tint))
            }.frame(width:32,height:22)
        } else {
            Image(systemName:command.icon).font(.system(size:21,weight:.medium))
                .symbolRenderingMode(.hierarchical).foregroundStyle(tint)
        }
    }
    func windowActions(_ items:[Command],tint:Color)->some View {
        HStack(spacing:9){
            ForEach(items){ action in
                let active=b.action==action
                Button {store.assign(action)} label:{
                    HStack(spacing:6){
                        Image(systemName:action.icon).foregroundStyle(tint).font(.system(size:15))
                        Text(action.name).font(.system(size:12,weight:.medium)).foregroundStyle(active ? tint:ink.text)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        if active {Image(systemName:"checkmark.circle.fill").foregroundStyle(tint).font(.system(size:12))}
                    }.frame(maxWidth:.infinity,minHeight:compact ? 33:38)
                }.buttonStyle(ChipButton(tint:tint,selected:active)).help(action.detail)
                    .accessibilityLabel(action.name).accessibilityValue(active ? "선택됨":"")
            }
        }
    }
    var shortcut:some View {
        Button {store.assign(.shortcut)} label:{
            HStack(spacing:12){
                Image(systemName:"keyboard").font(.system(size:20)).foregroundStyle(ink.blue)
                Text("사용자 단축키").font(.system(size:13,weight:.semibold))
                Spacer()
                if let chord=b.chord {KeyCap(title:chord.title)}
                Text(b.chord==nil ? "직접 지정":"다시 지정").font(.system(size:12)).foregroundStyle(ink.blue)
                Image(systemName:"chevron.right").font(.system(size:11)).foregroundStyle(ink.muted)
            }.padding(.horizontal,15).frame(maxWidth:.infinity,minHeight:compact ? 44:50)
        }.buttonStyle(ChipButton(tint:ink.blue,selected:b.action == .shortcut))
    }
}
