import SwiftUI

struct DeviceDrawing:View {
    @Environment(\.ink) private var ink
    @ObservedObject var store:Store
    var body:some View {
        Canvas {ctx,s in
            let mouse=store.surface == .mouse
            let g=store.current, tint=ink.accent
            for x in stride(from:CGFloat(5),to:s.width,by:13) {
                for y in stride(from:CGFloat(5),to:s.height,by:13) {
                    ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:1.5,height:1.5)),with:.color(ink.grid))
                }
            }
            let h=min(s.height-20,mouse ? 156:122)
            let w=mouse ? h*0.61:min(s.width-30,h*1.52)
            let r=CGRect(x:(s.width-w)/2,y:(s.height-h)/2,width:w,height:h)
            let outline=Path(roundedRect:r,cornerRadius:mouse ? w*0.46:12)
            ctx.fill(Path(roundedRect:r.offsetBy(dx:0,dy:2),cornerRadius:mouse ? w*0.46:12),with:.color(ink.muted.opacity(0.32)))
            ctx.fill(outline,with:.linearGradient(Gradient(colors:ink.devices),startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
            ctx.stroke(outline,with:.color(ink.muted.opacity(0.72)),lineWidth:1.0)
            if mouse {
                ctx.fill(Path(roundedRect:CGRect(x:r.midX-6,y:r.maxY-19,width:12,height:3),cornerRadius:1),with:.color(ink.line))
            }
            func circle(_ p:CGPoint,_ rad:CGFloat,_ c:Color,_ solid:Bool=true){
                let path=Path(ellipseIn:CGRect(x:p.x-rad,y:p.y-rad,width:rad*2,height:rad*2))
                if solid {ctx.fill(path,with:.color(c))} else {ctx.stroke(path,with:.color(c),lineWidth:1.35)}
            }
            if let corner=g.corner {
                let size=CGSize(width:w*Corner.fraction,height:h*Corner.fraction)
                let region=CGRect(origin:CGPoint(x:corner.left ? r.minX:r.maxX-size.width,
                                                 y:corner.top ? r.minY:r.maxY-size.height),size:size)
                let color=g.motion == .click ? ink.pink:tint
                var layer=ctx
                layer.clip(to:outline)
                layer.fill(Path(region),with:.color(color.opacity(0.28)))
                layer.stroke(Path(region),with:.color(color),style:StrokeStyle(lineWidth:1.25,dash:[3,2]))
                if store.live.isEmpty {
                    let center=CGPoint(x:region.midX+(corner.left ? 1:-1)*size.width*(mouse ? 0.13:0),
                                       y:region.midY+(corner.top ? 1:-1)*size.height*(mouse ? 0.15:0))
                    let scale=min(size.width,size.height)*(mouse ? 0.32:0.34)
                    let radius=g.count == 1 ? min(6,scale*0.8):min(4,scale*0.44)
                    for i in 0..<g.count {
                        let angle=CGFloat(i)*2*CGFloat.pi/CGFloat(g.count) - .pi/2
                        let distance:CGFloat=g.count == 1 ? 0:scale*0.84
                        let p=CGPoint(x:center.x+distance*cos(angle),y:center.y+distance*sin(angle))
                        circle(p,radius,color,g.motion == .click)
                    }
                    ctx.draw(Image(systemName:g.motion.icon),at:CGPoint(x:r.midX,y:r.midY))
                }
            }
            if !store.live.isEmpty {
                for touch in store.live {
                    let p=CGPoint(x:r.minX+r.width*CGFloat(touch.x),y:r.maxY-r.height*CGFloat(touch.y))
                    circle(p,13,tint.opacity(0.20));circle(p,6,tint)
                }
            } else if g.corner == nil {
                func arrow(_ p:CGPoint,_ end:CGPoint) {
                    let angle=atan2(end.y-p.y,end.x-p.x)
                    let dx=cos(angle), dy=sin(angle)
                    var track=Path();track.move(to:p);track.addLine(to:end)
                    for sign:CGFloat in [-1,1] {
                        track.move(to:end);track.addLine(to:CGPoint(x:end.x-dx*6+sign*dy*4,y:end.y-dy*6+sign*dx*4))
                    }
                    ctx.stroke(track,with:.color(tint),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
                }
                let motion=g.motion
                let horizontal=motion == .left || motion == .right
                let diagonal=motion.family == .diagonal
                let dx:CGFloat=[Motion.left,.upLeft,.downLeft].contains(motion) ? -1 : ([Motion.right,.upRight,.downRight].contains(motion) ? 1:0)
                let dy:CGFloat=[Motion.up,.upLeft,.upRight].contains(motion) ? -1 : ([Motion.down,.downLeft,.downRight].contains(motion) ? 1:0)
                let length=mouse ? min(w*0.42,32):CGFloat(diagonal ? 38:54)
                let ideal:CGFloat=motion == .forceClick ? 29:(mouse ? 17:20)
                let room=max(0,(horizontal ? h:w) - (mouse ? 24:26))
                let step=min(ideal,room/CGFloat(max(1,g.count-1)))
                let radius=min(9,step*0.48)
                if motion == .hold {
                    ctx.draw(Image(systemName:"timer"),at:CGPoint(x:r.midX,y:r.midY-23))
                }
                if motion.family == .rotation {
                    ctx.draw(Image(systemName:motion.icon),at:CGPoint(x:r.midX,y:r.midY))
                }
                for i in 0..<g.count {
                    let offset=(CGFloat(i)-CGFloat(g.count-1)/2)*step
                    var p:CGPoint
                    if motion.family == .scale {
                        let angle=CGFloat(i)*2*CGFloat.pi/CGFloat(g.count)
                        func radial(_ radius:CGFloat)->CGPoint {
                            CGPoint(x:r.midX+radius*cos(angle),y:r.midY+radius*sin(angle))
                        }
                        let outer=h*0.39
                        p=radial(motion == .pinch ? outer:17)
                        arrow(p,radial(motion == .pinch ? 14:outer))
                    } else if motion.family == .rotation {
                        let side:CGFloat=i==0 ? -1:1
                        let sign:CGFloat=motion == .clockwise ? 1:-1
                        p=CGPoint(x:r.midX+side*26,y:r.midY-side*sign*16)
                        arrow(p,CGPoint(x:p.x,y:r.midY+side*sign*16))
                    } else {
                        let xOffset:CGFloat=diagonal ? offset*0.68 : (horizontal ? 0:offset)
                        let yOffset:CGFloat=diagonal ? -offset*0.68*dx*dy : (horizontal ? offset:0)
                        p=CGPoint(x:r.midX+xOffset-dx*length/2,y:r.midY+yOffset-dy*length/2)
                        if dx != 0 || dy != 0 {arrow(p,CGPoint(x:p.x+dx*length,y:p.y+dy*length))}
                    }
                    let fixed=(i==0 && g.motion == .tipRight) || (i==1 && g.motion == .tipLeft)
                    let color=fixed ? ink.muted:tint
                    circle(p,radius,color.opacity(0.19)); circle(p,radius*0.5,color)
                    if (motion.family == .press || g.tip) && !fixed {circle(p,radius,color,false)}
                    if g.motion == .forceClick {
                        circle(p,12,ink.pink.opacity(0.85),false)
                        circle(p,4,ink.pink)
                    }
                    if g.motion == .click {
                        circle(p,radius*0.67,color)
                    }
                }
                if motion == .click {
                    ctx.draw(Image(systemName:motion.icon),at:CGPoint(x:r.midX,y:r.midY+26))
                }
            }
        }.accessibilityLabel(store.current.title+" 동작 예시")
    }
}

struct Inspector:View {
    @Environment(\.ink) private var ink
    @ObservedObject var store:Store
    var compact:Bool
    var g:GestureID {store.current}
    var rule:BindingRule {store.rule(g)}
    var body:some View {
        VStack(spacing:0){
            HStack{
                Text("제스처 설정").font(.system(size:17,weight:.bold))
                Spacer()
                Toggle("",isOn:Binding(get:{rule.enabled && rule.ready},set:{on in
                    var value=rule;value.enabled=on;store.change(g,value)
                })).labelsHidden().toggleStyle(.switch).controlSize(.small).disabled(!rule.ready)
                    .help("이 제스처만 켜거나 끄기").accessibilityLabel("선택한 제스처 사용")
            }.frame(height:51).padding(.horizontal,18)
            ScrollView {
                VStack(alignment:.leading,spacing:compact ? 10:16){
                    device
                    VStack(alignment:.leading,spacing:7){
                        Text(g.title).font(.system(size:17,weight:.bold))
                        Text(g.hint).font(.system(size:13)).lineSpacing(4).foregroundStyle(ink.muted).fixedSize(horizontal:false,vertical:true)
                    }
                    Hairline()
                    VStack(alignment:.leading,spacing:10){
                        Text("실행 조건").font(.system(size:13,weight:.semibold))
                        HStack(spacing:6){
                            ForEach([false,true],id:\.self){on in
                                Button {
                                    var value=rule;value.requiresOption=on;store.change(g,value)
                                } label:{
                                    Text(on ? "⌥ 누를 때만":"항상").font(.system(size:12,weight:.medium))
                                        .frame(maxWidth:.infinity,minHeight:32)
                                        .foregroundStyle(rule.requiresOption==on ? ink.accent:ink.muted)
                                }.buttonStyle(ChipButton(tint:ink.accent,selected:rule.requiresOption==on,radius:7))
                            }
                        }.disabled(!rule.ready).opacity(rule.ready ? 1:0.55)
                        Text(conditionHint)
                            .font(.system(size:12)).foregroundStyle(ink.muted).fixedSize(horizontal:false,vertical:true)
                    }
                    Hairline()
                    if g.corner != nil {
                        Label("가로와 세로 각각 \(Int(Corner.fraction*100))% 안쪽이 코너예요. 코너 동작이 일반 \(g.motion.label)보다 우선해요.",systemImage:g.icon)
                            .font(.system(size:12)).foregroundStyle(ink.muted).lineSpacing(2)
                            .fixedSize(horizontal:false,vertical:true)
                    } else if g.motion == .forceClick {
                        VStack(alignment:.leading,spacing:8) {
                            Label("2단계 압력 · Force Click",systemImage:"circle.circle.fill")
                                .font(.system(size:13,weight:.semibold)).foregroundStyle(ink.pink)
                            Text("일반 클릭과 포스 클릭을 모두 등록해도 한 번에 한 동작만 실행돼요.")
                                .font(.system(size:12)).foregroundStyle(ink.muted).lineSpacing(2)
                                .fixedSize(horizontal:false,vertical:true)
                            Text("인식되지 않으면 시스템 설정 → 트랙패드에서 ‘세게 클릭 및 햅틱 피드백’을 확인하세요.")
                                .font(.system(size:12)).foregroundStyle(ink.muted).lineSpacing(2)
                                .fixedSize(horizontal:false,vertical:true)
                        }
                    } else if g.motion.family == .swipe || g.motion.family == .diagonal {
                        VStack(spacing:9){
                            HStack{
                                Text("쓸기 인식 거리").font(.system(size:13,weight:.semibold))
                                Spacer()
                                Text("\(Int((store.config[store.surface].distance*100).rounded()))%").font(mono(12,.medium)).foregroundStyle(ink.accent)
                            }
                            Slider(value:Binding(get:{store.config[store.surface].distance},set:{store.config[store.surface].distance=$0}),in:0.08...0.32,step:0.01)
                                .controlSize(.small).accessibilityLabel("기기 전체 쓸기 인식 거리")
                            HStack {Text("짧게");Spacer();Text("길게")}.font(.system(size:11)).foregroundStyle(ink.muted)
                        }.help("선택한 기기의 모든 쓸기에 적용돼요.")
                    } else if g.motion.family == .scale || g.motion.family == .rotation {
                        Label("앱에서 확대나 회전이 함께 작동하면 ⌥ 키 조건을 사용해 보세요.",systemImage:"hand.pinch")
                            .font(.system(size:12)).foregroundStyle(ink.muted).fixedSize(horizontal:false,vertical:true)
                    }
                }.padding(.horizontal,18).padding(.bottom,14)
            }
            Hairline()
            HStack(spacing:6) {
                Circle().fill(store.connected(store.surface) ? ink.success:ink.orange).frame(width:7,height:7)
                Text(store.surface.title+(store.connected(store.surface) ? " 연결됨":" 연결 확인")).font(.system(size:12)).foregroundStyle(ink.muted)
                Spacer()
                Button {store.reconnect()} label:{Image(systemName:"arrow.clockwise")}.buttonStyle(ToolButton()).help("기기 다시 검색").accessibilityLabel("기기 다시 검색")
            }.padding(.leading,18).padding(.trailing,9).frame(height:43)
        }.background(ink.surface)
    }
    private var conditionHint:String {
        if g.defaultsToOption {
            if rule.requiresOption {return "평소 포인터 조작과 겹치지 않도록 처음에는 ⌥ 키와 함께 사용해요."}
            if g.motion == .click {return "다른 앱에서 한 손가락 기본 클릭을 이 동작이 대신해요."}
            return "포인터를 움직이거나 손을 뗄 때도 실행될 수 있어요."
        }
        return rule.ready ? "기본 손짓과 겹치면 ⌥ 키 조건을 사용해 보세요." : "동작을 연결하면 조건을 고를 수 있어요."
    }
    var device:some View {
        VStack(spacing:0) {
            DeviceDrawing(store:store).frame(height:compact ? 116:154)
            HStack {
                if !store.live.isEmpty {
                    Label("\(store.live.count)개 감지",systemImage:"waveform").foregroundStyle(ink.accent)
                } else if store.finding {Text("손짓을 기다리는 중").foregroundStyle(ink.accent)}
                else {Label("손짓 미리보기",systemImage:"hand.draw").foregroundStyle(ink.muted)}
            }.font(.system(size:11,weight:.medium)).padding(.bottom,compact ? 6:11)
        }.background(ink.bg,in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(store.finding ? ink.accent:ink.line))
    }
}
