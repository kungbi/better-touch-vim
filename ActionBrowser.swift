import SwiftUI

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
    var detail:String {
        switch self {
        case .closeHovered:return "일반 창이나 Mission Control 미리보기 위에서 닫아요."
        case .closeFocused:return "현재 활성 창의 닫기 버튼을 눌러요."
        case .left:return "활성 창을 화면 왼쪽 절반에 맞춰요."
        case .right:return "활성 창을 화면 오른쪽 절반에 맞춰요."
        case .top:return "화면 위쪽 절반을 채워요."
        case .bottom:return "화면 아래쪽 절반을 채워요."
        case .restore:return "배치하기 전의 위치와 크기로 돌려요."
        case .minimize:return "활성 창을 Dock으로 내려요."
        case .minimizeHovered:return "포인터가 가리키는 창만 Dock으로 내려요. Mission Control에서도 쓸 수 있어요."
        case .maximize:return "메뉴 막대와 Dock을 제외한 영역을 채워요."
        case .center:return "창을 현재 화면 가운데로 옮겨요."
        case .previous:return "마지막으로 사용한 앱으로 전환해요."
        case .desktop:return "Mission Control에서 열려 있는 창을 봐요."
        case .cycle:return "같은 앱에서 다음 창으로 전환해요."
        case .expose:return "사용 중인 앱의 창을 모아 봐요."
        case .shortcut:return "현재 사용 중인 앱에 키 조합을 보내요."
        case .none:return "아래에서 동작을 선택하거나 단축키를 지정하세요."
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
            case .left:pane(0.04,0.07,0.44,0.86)
            case .right:pane(0.52,0.07,0.44,0.86)
            case .top:pane(0.04,0.07,0.92,0.40)
            case .bottom:pane(0.04,0.53,0.92,0.40)
            case .maximize:pane(0.04,0.07,0.92,0.86)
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
            case .none,.shortcut:break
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
            ScrollView {
                VStack(alignment:.leading,spacing:compact ? 10:13){
                    summary
                    group("창 배치",[.left,.right,.top,.bottom,.maximize,.restore,.center],ink.accent)
                    VStack(spacing:8) {
                        windowActions([.minimizeHovered,.minimize],tint:ink.orange)
                        windowActions([.closeHovered,.closeFocused],tint:ink.pink)
                    }
                    group("앱과 창 전환",[.previous,.cycle,.desktop,.expose],ink.dracula ? ink.blue:ink.lilac)
                    shortcut
                }.frame(maxWidth:610).padding(.horizontal,20).padding(.bottom,compact ? 12:20).padding(.top,2).frame(maxWidth:.infinity)
            }
        }.background(ink.bg)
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
                        Image(systemName:command.icon).font(.system(size:21,weight:.medium))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(selected ? ink.accent:color).frame(height:23)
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
