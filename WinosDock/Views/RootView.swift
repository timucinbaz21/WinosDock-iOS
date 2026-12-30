import SwiftUI

/// 4 sekme: Dock, Ekran, Kontrol, Kamera (Bölüm 1.5).
struct RootView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @State private var showConnect = false

    var body: some View {
        TabView {
            DockView(showConnect: $showConnect)
                .tabItem { Label("Dock", systemImage: "square.grid.2x2") }
            ScreenView()
                .tabItem { Label("Ekran", systemImage: "display") }
            ControlView()
                .tabItem { Label("Kontrol", systemImage: "cursorarrow.rays") }
            CameraView()
                .tabItem { Label("Kamera", systemImage: "camera") }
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
}

#Preview {
    RootView().environmentObject(ConnectionManager())
}
