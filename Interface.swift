import SwiftUI
import AppKit

func mono(_ size:CGFloat,_ weight:Font.Weight = .regular)->Font {.system(size:size,weight:weight,design:.monospaced)}

struct ToolButton:ButtonStyle {
    @Environment(\.ink) private var ink
    var active=false
    @State private var over=false
    func makeBody(configuration:Configuration)->some View{
        configuration.label.padding(.horizontal,11).frame(height:33)
            .background(RoundedRectangle(cornerRadius:7).fill(configuration.isPressed ? ink.line : over || active ? ink.raised:Color.clear))
            .contentShape(Rectangle()).onHover{over=$0}
    }
}


struct Hairline:View {
    @Environment(\.ink) private var ink
    var vertical=false
    var body:some View {
        Rectangle().fill(ink.line).frame(width:vertical ? 1:nil,height:vertical ? nil:1)
    }
}
struct ChipButton: ButtonStyle {
    @State private var hover=false
    var tint:Color
    var selected=false
    var radius:CGFloat=9
    func makeBody(configuration:Configuration)->some View {
        configuration.label
            .background(RoundedRectangle(cornerRadius:radius).fill(selected ? tint.opacity(0.14):hover ? Color.white.opacity(0.09):Color.white.opacity(0.035)))
            .overlay(RoundedRectangle(cornerRadius:radius).stroke(selected ? tint.opacity(0.7):hover ? tint.opacity(0.5):Color.white.opacity(0.06)))
            .opacity(configuration.isPressed ? 0.6:1)
            .contentShape(RoundedRectangle(cornerRadius:radius))
            .onHover{hover=$0}
    }
}
struct KeyCap:View {
    @Environment(\.ink) private var ink
    let title:String
    var body:some View {
        Text(title).font(mono(11,.semibold)).foregroundStyle(ink.text).padding(.horizontal,5).frame(minWidth:19,minHeight:19)
            .background(RoundedRectangle(cornerRadius:4).fill(Color.white.opacity(0.07)))
            .overlay(RoundedRectangle(cornerRadius:4).stroke(Color.white.opacity(0.14)))
    }
}
struct ToolbarView:View {
    @Environment(\.ink) private var ink
    @ObservedObject var store:Store
    private var sideWidth:CGFloat {BetterTouchVim.beta ? 255:225}
    var body:some View {
        HStack(spacing:8){
            HStack(spacing:7) {
                Image(nsImage:GestureIcon.toolbar).resizable().interpolation(.high)
                    .frame(width:36,height:36).accessibilityHidden(true)
                Text(BetterTouchVim.displayName).font(mono(18,.bold)).tracking(-0.55)
                    .lineLimit(1).minimumScaleFactor(0.90)
            }.frame(width:sideWidth,alignment:.leading)
            Spacer(minLength:0)
            HStack(spacing:3) {
                ForEach(Surface.allCases){ s in
                    let active=store.surface == s
                    Button {store.select(s)} label:{
                        HStack(spacing:8){
                            Image(systemName:s.icon).font(.system(size:15,weight:.medium))
                            Text(s.title).font(.system(size:13,weight:.semibold))
                            Circle().fill(store.connected(s) ? ink.success:ink.orange).frame(width:6,height:6)
                        }.frame(width:133,height:33)
                        .foregroundStyle(active ? (ink.dracula ? ink.blue:ink.text):ink.muted)
                        .background(RoundedRectangle(cornerRadius:8).fill(active ? ink.selection:.clear))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).help(s.title+(store.connected(s) ? " 연결됨":" 미연결"))
                    .accessibilityValue(active ? "선택됨":"")
                }
            }.padding(3).background(RoundedRectangle(cornerRadius:11).fill(ink.bg))
            Spacer(minLength:0)
            HStack(spacing:9) {
                Toggle("제스처 실행",isOn:Binding(get:{store.active},set:{store.setEnabled($0)}))
                    .font(.system(size:13,weight:.medium)).toggleStyle(.switch).controlSize(.small)
                    .help("편집기를 벗어나면 지정한 동작을 실행합니다.")
                Divider().frame(height:20).padding(.horizontal,3)
                Button {store.settings=true} label:{Image(systemName:"gearshape").font(.system(size:16))}.buttonStyle(ToolButton())
                    .help("설정  ⌘,").accessibilityLabel("편집기 설정")
            }.frame(width:sideWidth,alignment:.trailing)
        }.padding(.horizontal,20).padding(.bottom,10).frame(height:57).background(ink.surface)
    }
}
struct MainScreen:View {
    private var ink:Ink {Ink(store.config.theme)}
    @ObservedObject var store:Store
    var body:some View{
        VStack(spacing:0){
            ToolbarView(store:store)
            Hairline()
            if store.blockedByPermission || store.needsClickRepair {
                HStack(spacing:10){
                    Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(ink.orange)
                    Text(store.blockedByPermission ? "창 제어 권한이 없어 창 배치, 최소화, 닫기와 단축키가 실행되지 않아요." : "다른 앱에서 클릭을 감지할 수 없어요.")
                        .font(.system(size:13,weight:.medium)).lineLimit(2)
                    Spacer()
                    Button(store.blockedByPermission ? "창 제어 권한 설정":"다시 연결"){
                        if store.blockedByPermission {store.permission()} else {store.refreshClickAccess()}
                    }.buttonStyle(ToolButton(active:true)).foregroundStyle(ink.orange)
                }.padding(.horizontal,18).frame(height:45).background(ink.orange.opacity(0.09))
                Hairline()
            }
            GeometryReader {geo in
                HStack(spacing:0){
                    Library(store:store).frame(width:min(315,max(239,geo.size.width*0.25)))
                    Hairline(vertical:true)
                    if store.matches.isEmpty {
                        VStack(spacing:14) {
                            Image(systemName:store.search.isEmpty ? "hand.tap":"magnifyingglass").font(.system(size:36,weight:.medium)).foregroundStyle(ink.accent)
                            Text(store.search.isEmpty ? "직접 등록한 제스처만 실행돼요" : "일치하는 제스처가 없어요").font(.title3.bold())
                            Text(store.search.isEmpty ? "손짓을 하거나 목록에서 고른 다음 동작을 연결하세요." : "검색어를 바꾸거나 전체 목록에서 선택하세요.").foregroundStyle(ink.muted)
                            HStack(spacing:10) {
                                Button("목록에서 고르기"){store.showAll(true)}.buttonStyle(ToolButton(active:true))
                                Button(store.finding ? "인식 취소":"손짓으로 찾기"){store.beginFind()}.buttonStyle(ToolButton(active:true)).foregroundStyle(ink.accent)
                            }
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    } else {
                        ActionBrowser(store:store,compact:geo.size.height<590).frame(maxWidth:.infinity,maxHeight:.infinity)
                        Hairline(vertical:true)
                        Inspector(store:store,compact:geo.size.height<590).frame(width:min(330,max(243,geo.size.width*0.254)))
                    }
                }
            }
            Hairline()
            StatusLine(store:store)
        }.frame(minWidth:916,minHeight:620).background(ink.bg).foregroundStyle(ink.text)
        .tint(ink.accent).preferredColorScheme(.dark)
        .environment(\.ink,ink)
        .sheet(isPresented:$store.settings) {SettingsPanel(store:store)}
        .sheet(isPresented:$store.recording) {
            VStack(spacing:18) {
                Image(systemName:"keyboard").font(.system(size:32)).foregroundStyle(ink.accent)
                Text(store.current.title+"에 단축키 지정").font(.title2.bold())
                Text(store.recordingHint).foregroundStyle(ink.muted).multilineTextAlignment(.center)
                HStack{KeyCap(title:"⌘"); KeyCap(title:"⌥"); KeyCap(title:"⌃");Text("중 하나와 다른 키를 함께 누르세요.").font(.system(size:12))}
                Button("취소"){store.recording=false}.keyboardShortcut(.cancelAction)
            }.padding(34).frame(width:430).background(ink.bg).foregroundStyle(ink.text)
                .environment(\.ink,ink).preferredColorScheme(.dark)
        }
    }
}

struct StatusLine:View {
    @Environment(\.ink) private var ink
    @ObservedObject var store:Store
    var body:some View {
        HStack(spacing:10){
            Text(store.recording ? "INSERT":store.finding ? "FIND":"NORMAL").font(mono(11,.bold)).tracking(0.65)
                .frame(width:84,height:32).foregroundStyle(ink.bg).background(store.recording ? ink.pink:store.finding ? ink.blue:ink.accent)
            Text(store.error ?? (store.finding ? "연결된 기기에서 원하는 손짓을 해보세요. Esc로 취소":store.message))
                .font(.system(size:12)).lineLimit(1).foregroundStyle(store.error == nil ? ink.text:ink.orange).help(store.error ?? store.message)
            Spacer(minLength:4)
            if store.config.needsClickInput && store.clickReady {
                Label("클릭 감지 중",systemImage:"checkmark.circle.fill").font(.system(size:12)).foregroundStyle(ink.success)
                Divider().frame(height:14)
            } else if !store.trusted && !store.blockedByPermission {
                Button {store.permission()} label:{
                    Label("창 제어 권한 설정",systemImage:"lock").font(.system(size:12,weight:.medium)).foregroundStyle(ink.orange)
                }.buttonStyle(.plain).help("창 배치와 단축키를 사용하려면 macOS에서 \(BetterTouchVim.displayName)을 허용하세요.")
                Divider().frame(height:14)
            }
            Text("h l  기기   j k  이동").font(mono(11)).foregroundStyle(ink.muted)
            Divider().frame(height:14)
            if BetterTouchVim.beta {
                Text("v\(Updates.shared.version) Beta").font(mono(12,.medium)).foregroundStyle(ink.muted).padding(.trailing,10)
            } else {
                UpdateStatus().fixedSize().padding(.trailing,10)
            }
        }.frame(height:32).background(ink.raised)
    }
}

private struct UpdateStatus: View {
    @Environment(\.ink) private var ink
    @ObservedObject private var updates = Updates.shared

    var body: some View {
        let available = updates.availableVersion != nil
        let tint = available ? ink.success : ink.blue
        HStack(spacing:9) {
            Text("v" + updates.version)
                .font(mono(12,.medium)).foregroundStyle(ink.muted)
                .accessibilityLabel("현재 버전 \(updates.version)")
            Button { updates.check() } label: {
                HStack(spacing:5) {
                    if let version = updates.availableVersion {
                        Image(systemName:"arrow.up.circle.fill")
                        Text("v\(version) 업데이트 가능")
                    } else if updates.checking {
                        ProgressView().controlSize(.mini)
                        Text("확인 중…")
                    } else {
                        Image(systemName:"arrow.triangle.2.circlepath")
                        Text("업데이트 확인")
                    }
                }
                .font(.system(size:12,weight:.semibold)).foregroundStyle(tint)
                .padding(.horizontal,9).frame(height:24)
            }
            .buttonStyle(ChipButton(tint:tint,selected:available,radius:6))
            .disabled(!updates.canCheck)
            .help(available ? "새 버전의 변경 사항과 설치 옵션 보기" : "지금 업데이트 확인")
        }
    }
}

struct SettingsPanel:View {
    @ObservedObject private var updates = Updates.shared
    private var ink:Ink {Ink(store.config.theme)}
    @ObservedObject var store:Store
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {Text("편집기 설정").font(.title2.bold());Spacer();Button("완료"){store.settings=false}.keyboardShortcut(.defaultAction)}
            Divider()
            Text("테마").font(.headline)
            HStack(spacing:8) {
                ForEach(EditorTheme.allCases,id:\.rawValue) { theme in
                    let selected=theme == ink.theme
                    let sample=Ink(theme.rawValue)
                    Button {store.config.theme=theme.rawValue} label:{
                        VStack(spacing:9) {
                            HStack(spacing:4) {
                                ForEach([sample.accent,sample.blue,sample.pink],id:\.self) { swatch in
                                    Circle().fill(swatch).frame(width:9,height:9)
                                }
                            }
                            Text(theme.name).font(mono(12,.semibold)).foregroundStyle(selected ? theme.accent:ink.text)
                        }.frame(maxWidth:.infinity,minHeight:59)
                    }
                    .buttonStyle(ChipButton(tint:theme.accent,selected:selected))
                    .accessibilityValue(selected ? "선택됨":"")
                }
            }
            Divider()
            HStack {Text(store.surface.title+" 쓸기 인식 거리").font(.headline);Spacer();Text("\(Int((store.config[store.surface].distance*100).rounded()))%").font(mono(14)).foregroundStyle(ink.accent)}
            Slider(value:Binding(get:{store.config[store.surface].distance},set:{store.config[store.surface].distance=$0}),in:0.08...0.32,step:0.01)
            Text("값이 작을수록 짧은 움직임에도 반응해요. 기기별로 따로 저장돼요.").foregroundStyle(ink.muted)
            Divider()
            if BetterTouchVim.beta {
                Text("Beta 설정은 따로 저장돼요. 중복 실행을 피하려면 한 버전에서만 제스처 실행을 켜세요.")
                    .foregroundStyle(ink.muted).font(.callout).fixedSize(horizontal:false,vertical:true)
            } else {
                VStack(alignment:.leading,spacing:10) {
                    HStack {
                        Label("업데이트", systemImage:"arrow.triangle.2.circlepath").font(.headline)
                        Text("v" + updates.version).font(mono(12)).foregroundStyle(ink.muted)
                        Spacer()
                        Button("지금 확인…") {
                            store.settings = false
                            DispatchQueue.main.async { updates.check() }
                        }.disabled(!updates.canCheck)
                    }
                    Toggle("하루 한 번 자동으로 확인", isOn:Binding(
                        get:{ updates.automatic }, set:{ updates.setAutomatic($0) }
                    )).toggleStyle(.switch).controlSize(.small)
                    Text("새 버전이 있으면 알려드려요. 설치는 직접 선택할 수 있어요.")
                        .foregroundStyle(ink.muted).font(.callout)
                }
            }
            Divider()
            HStack {
                Button("설정 파일 보기"){store.save();NSWorkspace.shared.activateFileViewerSelecting([Store.url])}
                Spacer()
                Button("이 기기 등록 지우기"){store.confirmReset=true}
            }
        }.padding(25).frame(width:515).environment(\.ink,ink).background(ink.surface).foregroundStyle(ink.text).tint(ink.accent).preferredColorScheme(.dark)
        .alert("이 기기의 등록을 모두 지우고 감도를 초기화할까요?",isPresented:$store.confirmReset){
            Button("취소",role:.cancel){}
            Button("초기화",role:.destructive){store.restoreDefaults()}
        }
    }
}
