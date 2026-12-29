import AppKit
import SwiftUI
import Combine

final class Delegate:NSObject, NSApplicationDelegate, NSMenuDelegate {
    let store=Store()
    var window:NSWindow!
    private var titleBarTheme:AnyCancellable?
    var status:NSStatusItem!
    var enableItem:NSMenuItem!
    func applicationDidFinishLaunching(_ notification:Notification) {
        let appName=BetterTouchVim.displayName
        Updates.shared.start()
        store.start()
        if CommandLine.arguments.contains("--show-click") {store.reveal(.mouse,GestureID(3,.click))}
        if CommandLine.arguments.contains("--show-minimize") {
            for device in Surface.allCases {
                if let gesture = device.gestures.first(where: {store.config[device].mappings[$0.id]?.action == .minimizeHovered}) {
                    store.reveal(device,gesture)
                    break
                }
            }
        }
        if CommandLine.arguments.contains("--show-force") {
            store.reveal(.pad,GestureID(3,.forceClick))
            store.search="포스 클릭"
            store.message="포스 클릭  ·  원하는 손가락 수를 고른 뒤 동작을 연결하세요."
        }
        let view=NSHostingView(rootView:MainScreen(store:store))
        view.pressureConfiguration=NSPressureConfiguration(pressureBehavior:.primaryDeepClick)
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:1110,height:728),styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
        window.title=appName
        window.appearance=NSAppearance(named:.darkAqua)
        window.titlebarAppearsTransparent=true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        titleBarTheme=store.$config.map(\.theme).removeDuplicates().sink { [weak self] id in
            self?.window.backgroundColor=NSColor(Ink(id).surface)
        }
        if let url=Bundle.main.url(forResource:"Icon",withExtension:"icns"),
           let image=NSImage(contentsOf:url) {NSApp.applicationIconImage=image}
        window.isReleasedWhenClosed=false;window.contentView=view
        window.contentMinSize=NSSize(width:916,height:620);window.center()
        // Preserve the editor position saved before the rename.
        window.setFrameAutosaveName("VimTouchThreePaneEditor")
        let main=NSMenu()
        let top=main.addItem(withTitle:appName,action:nil,keyEquivalent:"")
        let menu=NSMenu(title:appName)
        menu.addItem(withTitle:"편집기 열기",action:#selector(showEditor),keyEquivalent:"0").target=self
        menu.addItem(withTitle:"편집기 설정…",action:#selector(settings),keyEquivalent:",").target=self
        Updates.shared.addCheckItem(to: menu)
        menu.addItem(.separator())
        menu.addItem(withTitle:"창 닫기",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        menu.addItem(withTitle:"\(appName) 가리기",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        menu.addItem(withTitle:"\(appName) 종료",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        top.submenu=menu;NSApp.mainMenu=main
        status=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        GestureIcon.menuBar.accessibilityDescription=appName
        status.button?.image=GestureIcon.menuBar
        status.button?.toolTip=appName
        let popup=NSMenu()
        popup.addItem(withTitle:"\(appName) 열기",action:#selector(showEditor),keyEquivalent:"").target=self
        enableItem=popup.addItem(withTitle:"제스처 사용",action:#selector(toggle),keyEquivalent:"")
        enableItem.target=self
        popup.addItem(withTitle:"기기 다시 검색",action:#selector(rescan),keyEquivalent:"").target=self
        Updates.shared.addCheckItem(to: popup)
        popup.addItem(.separator())
        popup.addItem(withTitle:"종료",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        popup.delegate=self;status.menu=popup
        showEditor()
        window.makeFirstResponder(nil)
        if CommandLine.arguments.contains("--setup-access") && store.blockedByPermission {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.8) { [weak self] in
                guard let self,self.store.blockedByPermission else{return}
                self.store.permission()
            }
        }
    }
    func menuNeedsUpdate(_ menu:NSMenu){enableItem.state=store.active ? .on:.off}
    @objc func toggle(){store.setEnabled(!store.active)}
    @objc func rescan(){store.reconnect()}
    @objc func settings(){showEditor();store.settings=true}
    @objc func showEditor(){window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)}
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {showEditor();return true}
    func applicationWillTerminate(_ notification:Notification){store.stop()}
}
@main enum BetterTouchVim {
    static let displayName = Bundle.main.object(forInfoDictionaryKey:"CFBundleDisplayName") as? String ?? "Better Touch Vim"
    static let beta = Bundle.main.bundleIdentifier == "local.vimtouch.editor.beta"

    static func main() {
        if CommandLine.arguments.contains("--test") {Tests.run();return}
        let app=NSApplication.shared
        if CommandLine.arguments.contains("--probe") {
            let mask=VTConnect({_,_,_,_ in })
            RunLoop.current.run(until:Date().addingTimeInterval(0.35))
            print("Multitouch mask",mask,"built-in",mask>0 && (mask&1)==1,"Magic Mouse",mask>0 && (mask&2)==2)
            VTDisconnect();return
        }
        if CommandLine.arguments.contains("--render") {Tests.render();return}
        let delegate=Delegate()
        app.setActivationPolicy(.regular)
        app.delegate=delegate
        withExtendedLifetime(delegate) {app.run()}
    }
}
