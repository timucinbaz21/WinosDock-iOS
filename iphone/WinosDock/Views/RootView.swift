import SwiftUI

/// 4 sekme: Dock, Ekran, Kontrol, Kamera (Bölüm 1.5). Yatay telefonda sekmeler solda dikey çubuk olur (FAZ 8).
/// Yansıtma açıkken tam ekran yansıtma gösterilir ve sekmeler gizlenir. Açılışta logo 3-5 saniye görünüp kalkar.
/// Sekme düğmeleri (Dock, Ekran, Kontrol, Kamera) 3,5 saniye dokunulmazsa gizlenir; ekrana dokununca geri gelir.
struct RootView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var showConnect = false
    @State private var selection = 0
    @State private var showSplash = true
    @State private var tabsVisible = false
    @State private var hideTabsWork: DispatchWorkItem?

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            ZStack {
                Color.wdBackground.ignoresSafeArea()
                // İçerik her yönde aynı görünüm ağacında kalır (CameraView ve kamera önizlemesi
                // yeniden oluşturulmaz); böylece telefon dönünce kamera donmaz.
                ZStack(alignment: .bottomLeading) {
                    tabContent
                        .frame(width: geo.size.width, height: geo.size.height)
                        .padding(.leading, landscape && tabsVisible ? 82 : 0)
                        .padding(.bottom, !landscape && tabsVisible ? 60 : 0)
                    if tabsVisible {
                        if landscape {
                            landscapeTabBar
                        } else {
                            bottomTabBar
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .simultaneousGesture(TapGesture().onEnded { revealTabs() })
                if showSplash {
                    splashView
                        .transition(.opacity)
                        .zIndex(10)
                }
            }
        }
        .tint(.wdAccent)
        .sheet(isPresented: $showConnect, onDismiss: { revealTabs() }) {
            ConnectView()
        }
        .fullScreenCover(isPresented: screenMirrorBinding) {
            MirrorView()
                .environmentObject(connection)
        }
        .onAppear {
            if connection.state != .paired {
                if connection.hasSavedServer {
                    // Bir kez eşleştirilen bilgisayara otomatik bağlan (QR gerekmez).
                    connection.autoConnect()
                } else {
                    showConnect = true
                }
            }
            // Açılış logosu 3,5 saniye görünür, sonra yumuşakça kalkar.
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.1) {
                withAnimation(.easeOut(duration: 0.4)) {
                    showSplash = false
                }
                revealTabs()
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                if connection.state != .paired {
                    connection.autoConnect()
                } else {
                    // Öne gelince kısayol listesini tazele (PC'de eklenen/silinen kısayollar hemen görünür).
                    connection.requestDockList()
                }
            }
        }
        .onDisappear {
            hideTabsWork?.cancel()
        }
        .onChange(of: selection) { newValue in
            // Sekme değişince o sekmeye ait medya kapanır. Yön değişimi (dönme) sekmeyi değiştirmez,
            // bu yüzden kamera/mikrofon/hoparlör dönünce kapanmaz.
            revealTabs()
            if newValue != 3 {
                connection.stopCamera()
                connection.stopMic()
            }
            if newValue != 1 {
                connection.stopSpeaker()
            }
        }
    }

    /// Sekme düğmelerini gösterir ve 3,5 saniye dokunma olmazsa gizler.
    private func revealTabs() {
        guard !showSplash else { return }
        hideTabsWork?.cancel()
        if !tabsVisible {
            withAnimation(.easeInOut(duration: 0.22)) {
                tabsVisible = true
            }
        }
        let work = DispatchWorkItem {
            withAnimation(.easeInOut(duration: 0.25)) {
                tabsVisible = false
            }
        }
        hideTabsWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: work)
    }

    /// Açılışta 3-5 saniye görünüp kalkan logo ekranı.
    private var splashView: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            VStack(spacing: 14) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 6)
                Text("WinosDock")
                    .font(.title2.bold())
                    .foregroundColor(.wdText)
            }
        }
    }

    /// Yansıtma açıkken tam ekran yansıtma gösterilir; alttaki Dock, Ekran, Kontrol, Kamera sekmeleri gizlenir.
    /// Kamera ve mikrofon yalnızca Kamera sekmesinden çıkınca, hoparlör Ekran sekmesinden çıkınca kapanır;
    /// telefon dönünce açık kalır.
    private var screenMirrorBinding: Binding<Bool> {
        Binding(
            get: { connection.screenActive },
            set: { isOn in
                if !isOn && connection.screenActive {
                    connection.stopScreen()
                }
            })
    }

    /// Portrede altta cam sekme çubuğu. Çubuk otomatik gizlenir.
    private var bottomTabBar: some View {
        HStack(spacing: 0) {
            tabButton(0, title: "Dock")
            tabButton(1, title: "Ekran")
            tabButton(2, title: "Kontrol")
            tabButton(3, title: "Kamera")
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .padding(.bottom, 2)
        .frame(maxWidth: .infinity)
        .background(
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(
            Rectangle()
                .fill(Color.wdBorder.opacity(0.5))
                .frame(height: 0.5),
            alignment: .top)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// Yatayda solda dikey cam sekme çubuğu.
    private var landscapeTabBar: some View {
        VStack(spacing: 4) {
            tabButton(0, title: "Dock")
            tabButton(1, title: "Ekran")
            tabButton(2, title: "Kontrol")
            tabButton(3, title: "Kamera")
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .frame(width: 82)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.ultraThinMaterial)
        .overlay(
            Rectangle()
                .fill(Color.wdBorder.opacity(0.6))
                .frame(width: 0.5),
            alignment: .trailing)
        .transition(.move(edge: .leading).combined(with: .opacity))
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selection {
        case 1:
            ScreenView()
        case 2:
            ControlView()
        case 3:
            CameraView()
        default:
            DockView(showConnect: $showConnect)
        }
    }

    private func tabButton(_ index: Int, title: String) -> some View {
        Button {
            selection = index
            revealTabs()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tabIcon(index))
                    .font(.system(size: 17, weight: .medium))
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundColor(selection == index ? .wdAccent : .wdMuted)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selection == index ? Color.wdAccent.opacity(0.14) : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func tabIcon(_ index: Int) -> String {
        switch index {
        case 1:
            return selection == 1 ? "display.fill" : "display"
        case 2:
            return "cursorarrow.rays"
        case 3:
            return selection == 3 ? "camera.fill" : "camera"
        default:
            return selection == 0 ? "square.grid.2x2.fill" : "square.grid.2x2"
        }
    }
}

#Preview {
    RootView().environmentObject(ConnectionManager())
}
