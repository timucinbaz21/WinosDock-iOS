import SwiftUI

/// 4 sekme: Dock, Ekran, Kontrol, Kamera (Bölüm 1.5). Yatay telefonda sekmeler solda dikey çubuk olur (FAZ 8).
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
        .accentColor(.wdAccent)
        .sheet(isPresented: $showConnect) {
            ConnectView()
        }
        .onAppear {
            if connection.state != .paired {
                showConnect = true
            }
        }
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
            VStack(spacing: 6) {
                tabButton(0, title: "Dock", icon: "square.grid.2x2")
                tabButton(1, title: "Ekran", icon: "display")
                tabButton(2, title: "Kontrol", icon: "cursorarrow.rays")
                tabButton(3, title: "Kamera", icon: "camera")
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
            .frame(width: 78)
            .background(Color.wdSurface1.ignoresSafeArea())
            Rectangle()
                .fill(Color.wdBorder)
                .frame(width: 1)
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

    private func tabButton(_ index: Int, title: String, icon: String) -> some View {
        Button {
            selection = index
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tabIcon(index))
                    .font(.footnote)
                Text(title)
                    .font(.caption2)
                    .lineLimit(1)
            }
            .foregroundColor(selection == index ? .wdAccent : .wdMuted)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selection == index ? Color.wdSurface2 : Color.clear))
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
