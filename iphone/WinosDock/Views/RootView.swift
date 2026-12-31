import SwiftUI

/// 4 sekme: Dock, Ekran, Kontrol, Kamera (Bölüm 1.5). Yatay telefonda sekmeler solda dikey çubuk olur (FAZ 8).
/// Yansıtma açıkken tam ekran yansıtma gösterilir ve sekmeler gizlenir.
struct RootView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showConnect = false
    @State private var selection = 0

    var body: some View {
        Group {
            if verticalSizeClass == .compact {
                landscapeLayout
            } else {
                portraitTabs
            }
        }
        .tint(.wdAccent)
        .sheet(isPresented: $showConnect) {
            ConnectView()
        }
        .fullScreenCover(isPresented: screenMirrorBinding) {
            MirrorView()
                .environmentObject(connection)
        }
        .onAppear {
            if connection.state != .paired {
                showConnect = true
            }
        }
        .onChange(of: selection) { newValue in
            // Sekme değişince o sekmeye ait medya kapanır. Yön değişimi (dönme) sekmeyi değiştirmez,
            // bu yüzden kamera/mikrofon/hoparlör dönünce kapanmaz.
            if newValue != 3 {
                connection.stopCamera()
                connection.stopMic()
            }
            if newValue != 1 {
                connection.stopSpeaker()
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

    private var portraitTabs: some View {
        TabView(selection: $selection) {
            DockView(showConnect: $showConnect)
                .tabItem { Label("Dock", systemImage: tabIcon(0)) }
                .tag(0)
            ScreenView()
                .tabItem { Label("Ekran", systemImage: tabIcon(1)) }
                .tag(1)
            ControlView()
                .tabItem { Label("Kontrol", systemImage: tabIcon(2)) }
                .tag(2)
            CameraView()
                .tabItem { Label("Kamera", systemImage: tabIcon(3)) }
                .tag(3)
        }
    }

    private var landscapeLayout: some View {
        HStack(spacing: 0) {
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
            .background(.ultraThinMaterial)
            Rectangle()
                .fill(Color.wdBorder.opacity(0.6))
                .frame(width: 0.5)
                .ignoresSafeArea()
            tabContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color.wdBackground.ignoresSafeArea())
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
