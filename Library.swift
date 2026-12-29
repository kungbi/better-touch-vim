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
                    let chosen=store.allGestures == all && !store.searching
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
                    Text(!store.searching ? "등록한 제스처가 없어요":"검색 결과가 없어요")
                    Button("전체 제스처 보기"){store.showAll(true)}.buttonStyle(.plain).foregroundStyle(ink.accent)
                }.font(.system(size:13)).foregroundStyle(ink.muted).frame(maxWidth:.infinity,maxHeight:.infinity)
            }else {
                ScrollViewReader {proxy in
                    ScrollView {
                        LazyVStack(spacing:2, pinnedViews:[.sectionHeaders]) {
                            ForEach(store.groups) { group in
                                let open = store.isExpanded(group.count)
                                Section {
                                    if open {
                                        ForEach(group.gestures) { g in
                                            if group.gestures.count > 2 && group.startsNewFamily(g) {
                                                Hairline().padding(.leading,40).padding(.vertical,3)
                                            }
                                            LibraryRow(store:store,g:g).id(g.id)
                                        }
                                    }
                                } header: {
                                    FingerHeader(group:group, expanded:open, searching:store.searching,
                                                 current:group.count == store.current.count) {
                                        store.toggleGroup(group.count)
                                    }.padding(.vertical,2).background(ink.surface)
                                }
                            }
                        }.padding(.horizontal,10).padding(.bottom,8)
                    }
                    .onChange(of:store.current,initial:true){previous,g in
                        if previous.count == g.count && previous != g {proxy.scrollTo(g.id)}
                        else {revealSelection(proxy)}
                    }
                    .onChange(of:store.allGestures){_,_ in revealSelection(proxy)}
                    .onChange(of:store.surface){_,_ in revealSelection(proxy)}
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
    private func revealSelection(_ proxy:ScrollViewProxy) {
        // Wait for the new device's expanded sections to be laid out.
        DispatchQueue.main.async {proxy.scrollTo(store.current.id,anchor:.center)}
    }
    var addMenu:some View {
        Menu {
            if store.available.isEmpty {Text("모든 제스처가 등록됐어요")}
            ForEach(store.addGroups) { group in
                Menu(group.title) {
                    ForEach(group.gestures) { g in
                        if group.startsNewFamily(g) { Divider() }
                        Button {store.reveal(store.surface,g)} label:{
                            Label(g.label,systemImage:g.icon)
                        }
                    }
                }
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
                .onChange(of:searching){_,on in store.focusSearch=on}
                .onChange(of:store.focusSearch){_,on in searching=on}
            if store.search.isEmpty {Text("⌘F").font(mono(11)).foregroundStyle(ink.muted)}
            else {Button {store.search="";searching=false} label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).accessibilityLabel("검색어 지우기")}
        }.padding(.horizontal,10).frame(height:34).background(RoundedRectangle(cornerRadius:8).fill(ink.bg))
        .overlay(RoundedRectangle(cornerRadius:8).stroke(searching ? ink.accent:ink.line))
    }
}

private struct FingerHeader: View {
    @Environment(\.ink) private var ink
    let group: FingerGroup
    let expanded: Bool
    let searching: Bool
    let current: Bool
    let toggle: () -> Void
    @State private var hover = false

    var body: some View {
        Group {
            if searching {
                heading
            } else {
                Button(action:toggle) { heading }
                    .buttonStyle(.plain)
                    .onHover { hover = $0 }
                    .accessibilityValue(expanded ? "펼쳐짐" : "접힘")
            }
        }
        .accessibilityLabel("\(group.title) 제스처 \(group.gestures.count)개")
        .accessibilityAddTraits(.isHeader)
    }

    private var heading: some View {
        HStack(spacing:8) {
            if !searching {
                Image(systemName:expanded ? "chevron.down" : "chevron.right")
                    .font(.system(size:10,weight:.bold)).frame(width:12)
                    .foregroundStyle(ink.muted)
            }
            Text(group.title).font(.system(size:13,weight:.bold))
            HStack(spacing:3) {
                ForEach(0..<group.count,id:\.self) { _ in
                    Circle().fill(current ? ink.accent : ink.muted).frame(width:5,height:5)
                }
            }.accessibilityHidden(true)
            Spacer()
            Text("\(group.gestures.count)개").font(.system(size:11,weight:.medium))
                .foregroundStyle(ink.muted)
        }
        .padding(.horizontal,10).frame(height:32)
        .background(RoundedRectangle(cornerRadius:7).fill(hover && !searching ? ink.raised : ink.bg))
        .contentShape(Rectangle())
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
                Image(systemName:g.icon).font(.system(size:b.ready ? 15:13,weight:.semibold)).frame(width:28,height:b.ready ? 28:24)
                    .foregroundStyle(tint).background(RoundedRectangle(cornerRadius:9).fill(tint.opacity(0.105)))
                VStack(alignment:.leading,spacing:4) {
                    Text(g.label).font(.system(size:13,weight:b.ready ? .semibold:.medium)).lineLimit(1).minimumScaleFactor(0.83).allowsTightening(true)
                    if b.ready {
                        Text((b.requiresOption ? "⌥  ":"")+b.title).font(.system(size:12)).foregroundStyle(selected ? (ink.dracula ? ink.text:ink.accent):ink.muted).lineLimit(1)
                    }
                }
                .layoutPriority(1)
                Spacer(minLength:1)
                if detected {Image(systemName:"waveform").foregroundStyle(ink.accent)}
                else if !b.ready {Image(systemName:"plus").foregroundStyle(ink.muted)}
                else if !b.enabled {Text("끔").font(.system(size:11)).foregroundStyle(ink.orange)}
                else if selected {Image(systemName:"chevron.right").font(.system(size:10,weight:.bold)).foregroundStyle(ink.accent)}
            }.padding(.leading,13).padding(.trailing,10).frame(maxWidth:.infinity,minHeight:b.ready ? 52:33)
            .background(RoundedRectangle(cornerRadius:10).fill(detected ? ink.accent.opacity(0.24):selected ? (ink.dracula ? ink.selection:ink.accent.opacity(0.135)):hover ? ink.raised:Color.clear))
            .overlay(alignment:.leading) {
                if ink.dracula && selected {Capsule().fill(ink.accent).frame(width:3,height:b.ready ? 32:20)}
            }
            .overlay(RoundedRectangle(cornerRadius:10).stroke(selected ? ink.accent.opacity(0.27):Color.clear))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).onHover{hover=$0}
        .accessibilityLabel("\(g.count)손가락 \(g.label) \(b.title)")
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
