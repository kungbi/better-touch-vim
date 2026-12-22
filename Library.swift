import SwiftUI

struct Library:View {
    @Environment(\.ink) private var ink
    @ObservedObject var store:Store
    @FocusState private var searching:Bool
    var body:some View {
        VStack(spacing:0){
            HStack(spacing:7){
                Text("제스처").font(.system(size:17,weight:.bold))
                Text("\(store.matches.count)").font(mono(12,.medium)).foregroundStyle(ink.muted)
                Spacer()
                addMenu
            }.frame(height:51).padding(.horizontal,17)
            searchBar.padding(.horizontal,14)
            HStack(spacing:2){
                ForEach([false,true],id:\.self){ all in
                    let chosen=store.allGestures == all && store.search.isEmpty
                    Button {store.showAll(all)} label:{
                        Text(all ? "전체 \(store.surface.gestures.count)" : "등록됨 \(store.registered.count)")
                            .font(.system(size:12,weight:.medium)).foregroundStyle(chosen ? ink.text:ink.muted)
                            .frame(maxWidth:.infinity,minHeight:27)
                            .background(RoundedRectangle(cornerRadius:6).fill(chosen ? ink.selection:.clear))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.padding(3).background(RoundedRectangle(cornerRadius:8).fill(ink.bg)).padding(.horizontal,14).padding(.vertical,11)
            if store.matches.isEmpty {
                VStack(spacing:12) {
                    Image(systemName:"magnifyingglass").font(.system(size:23))
                    Text(store.search.isEmpty ? "등록한 제스처가 없어요":"검색 결과가 없어요")
                    Button("전체 제스처 보기"){store.showAll(true)}.buttonStyle(.plain).foregroundStyle(ink.accent)
                }.font(.system(size:13)).foregroundStyle(ink.muted).frame(maxWidth:.infinity,maxHeight:.infinity)
            }else {
                ScrollViewReader {proxy in
                    ScrollView {
                        VStack(spacing:4){
                            ForEach(store.matches){g in
                                LibraryRow(store:store,g:g).id(g.id)
                            }
                        }.padding(.horizontal,10).padding(.bottom,8)
                    }
                    .onChange(of:store.current){_,g in proxy.scrollTo(g.id)}
                    .onChange(of:store.allGestures){_,_ in proxy.scrollTo(store.current.id)}
                }
            }
            Hairline()
            Button {store.beginFind()} label:{
                HStack(spacing:8){
                    Image(systemName:store.finding ? "xmark.circle":"hand.tap")
                    Text(store.finding ? "인식 대기 중 · 취소":"손짓으로 찾기")
                }.font(.system(size:13,weight:.semibold))
                .frame(maxWidth:.infinity,minHeight:38)
                .foregroundStyle(store.finding ? ink.accent:ink.text)
            }.buttonStyle(ChipButton(tint:ink.accent,selected:store.finding)).padding(13)
                .help("다음 손짓을 인식해 해당 제스처를 선택합니다. 저장된 동작은 실행되지 않아요.")
        }.background(ink.surface)
    }
    var addMenu:some View {
        Menu {
            if store.available.isEmpty {Text("모든 제스처가 등록됐어요")}
            ForEach(store.available) {g in
                Button {store.reveal(store.surface,g)} label:{Label(g.title,systemImage:g.motion.icon)}
            }
        } label:{Image(systemName:"plus").font(.system(size:13,weight:.bold)).frame(width:21,height:22)}
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .padding(3).background(RoundedRectangle(cornerRadius:7).fill(ink.accent.opacity(0.13)))
        .help("제스처 추가").accessibilityLabel("제스처 추가")
    }
    var searchBar:some View {
        HStack(spacing:7){
            Image(systemName:"magnifyingglass").foregroundStyle(ink.muted)
            TextField("제스처 또는 동작 검색",text:$store.search)
                .focused($searching).textFieldStyle(.plain).font(.system(size:13))
                .onSubmit {if let first=store.matches.first {store.reveal(store.surface,first)}}
                .onChange(of:store.search){_,query in
                    if !query.isEmpty, !store.matches.contains(store.current),let first=store.matches.first {store.current=first}
                    if query.isEmpty && !store.rule(store.current).ready {store.allGestures=true}
                }
                .onChange(of:searching){_,on in store.focusSearch=on}
                .onChange(of:store.focusSearch){_,on in searching=on}
            if store.search.isEmpty {Text("⌘F").font(mono(11)).foregroundStyle(ink.muted)}
            else {Button {store.search="";searching=false} label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).accessibilityLabel("검색어 지우기")}
        }.padding(.horizontal,10).frame(height:34).background(RoundedRectangle(cornerRadius:8).fill(ink.bg))
        .overlay(RoundedRectangle(cornerRadius:8).stroke(searching ? ink.accent:ink.line))
    }
}
struct LibraryRow:View {
    @Environment(\.ink) private var ink
    @ObservedObject var store:Store
    let g:GestureID
    @State private var hover=false
    private var tint:Color {
        if g.motion == .forceClick {return ink.lilac}
        if g.motion == .click {return ink.pink}
        if g.tip {return ink.orange}
        if g.motion == .tap {return ink.lilac}
        return g.motion == .up || g.motion == .down ? ink.blue:ink.accent
    }
    var body:some View {
        let b=store.rule(g)
        let selected=g==store.current, detected=store.lastID==g.id
        Button {store.choose(g)} label:{
            HStack(spacing:8){
                Image(systemName:g.motion.icon).font(.system(size:16,weight:.semibold)).frame(width:32,height:32)
                    .foregroundStyle(tint).background(RoundedRectangle(cornerRadius:9).fill(tint.opacity(0.105)))
                VStack(alignment:.leading,spacing:4) {
                    Text(g.title).font(.system(size:13,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.83).allowsTightening(true)
                    Text((b.requiresOption ? "⌥  ":"")+b.title).font(.system(size:12)).foregroundStyle(selected ? (ink.dracula ? ink.text:ink.accent):ink.muted).lineLimit(1)
                }
                .layoutPriority(1)
                Spacer(minLength:1)
                if detected {Image(systemName:"waveform").foregroundStyle(ink.accent)}
                else if !b.ready {Image(systemName:"plus").foregroundStyle(ink.muted)}
                else if !b.enabled {Text("끔").font(.system(size:11)).foregroundStyle(ink.orange)}
                else if selected {Image(systemName:"chevron.right").font(.system(size:10,weight:.bold)).foregroundStyle(ink.accent)}
            }.padding(.horizontal,9).frame(maxWidth:.infinity,minHeight:58)
            .background(RoundedRectangle(cornerRadius:10).fill(detected ? ink.accent.opacity(0.24):selected ? (ink.dracula ? ink.selection:ink.accent.opacity(0.135)):hover ? ink.raised:Color.clear))
            .overlay(alignment:.leading) {
                if ink.dracula && selected {Capsule().fill(ink.accent).frame(width:3,height:32)}
            }
            .overlay(RoundedRectangle(cornerRadius:10).stroke(selected ? ink.accent.opacity(0.27):Color.clear))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).onHover{hover=$0}
        .accessibilityLabel(g.title+" "+b.title)
        .contextMenu {
            Button("동작 편집"){store.choose(g)}
            Button("단축키 지정…"){store.choose(g);store.assign(.shortcut)}
            if b.ready {
                Divider()
                Button(b.enabled ? "제스처 끄기":"제스처 켜기"){
                    var rule=store.rule(g);rule.enabled.toggle();store.change(g,rule)
                }
                Button("연결 해제"){store.choose(g);store.assign(.none)}
            }
        }
    }
}
