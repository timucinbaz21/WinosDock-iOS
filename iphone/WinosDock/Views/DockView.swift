import SwiftUI
import UIKit

/// Dock sekmesi: üstte uygulama kısayolları, altta medya kartı (Bölüm 6.1).
struct DockView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Binding var showConnect: Bool
    @State private var showHelp = false
    @State private var isDragging = false
    @State private var seekPosition: Double = 0
    @State private var pendingSeek: Double?

    var body: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if connection.state != .paired {
                        offlineCard
                    } else if verticalSizeClass == .compact {
                        // Yatay telefonda iki sütun: solda kısayollar, sağda medya kartı (FAZ 8).
                        HStack(alignment: .top, spacing: 16) {
                            appGrid
                            mediaCard
                        }
                    } else {
                        appGrid
                        mediaCard
                    }
                }
                .padding(16)
            }
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Dock", text: HelpTexts.dock)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Dock")
                    .font(.title2.bold())
                    .foregroundColor(.wdText)
                Text(connection.state == .paired ? "Bağlı: \(connection.host ?? "")" : "Bağlı değil")
                    .font(.caption)
                    .foregroundColor(connection.state == .paired ? .wdSuccess : .wdMuted)
            }
            Spacer()
            Button {
                showHelp = true
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.title3)
                    .foregroundColor(.wdMuted)
                    .frame(width: 44, height: 44)
            }
        }
    }

    private var offlineCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Telefonunu bilgisayarına bağla")
                .font(.headline)
                .foregroundColor(.wdText)
            Text("Windows uygulamasında QR oluştur, sonra buradan okut. Bağlantı kaydı kalıcıdır; sonraki açılışlarda otomatik bağlanır.")
                .font(.footnote)
                .foregroundColor(.wdMuted)
            Button {
                showConnect = true
            } label: {
                Label("Bağlan", systemImage: "wifi")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(.wdAccent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
    }

    private var appGrid: some View {
        let apps = connection.dockApps
        let columns = gridColumns(count: apps.count)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Kısayollar")
                .font(.headline)
                .foregroundColor(.wdText)
            if apps.isEmpty {
                Text("Windows'ta Dock ekranından uygulama ekleyince burada görünür.")
                    .font(.footnote)
                    .foregroundColor(.wdMuted)
            } else {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(apps) { app in
                        Button {
                            connection.launch(appId: app.id)
                        } label: {
                            VStack(spacing: 6) {
                                appIcon(app)
                                    .frame(height: apps.count <= 2 ? 58 : (apps.count <= 4 ? 44 : 34))
                                Text(app.name)
                                    .font(.caption2)
                                    .foregroundColor(.wdMuted)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.wdSurface2))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.wdBorder, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
    }

    private func gridColumns(count: Int) -> [GridItem] {
        let countColumns = count <= 4 ? 2 : (count <= 6 ? 3 : 4)
        return Array(repeating: GridItem(.flexible(), spacing: 10), count: countColumns)
    }

    @ViewBuilder
    private func appIcon(_ app: DockApp) -> some View {
        if app.resolvedIconType == "emoji" {
            Text(app.icon ?? "•")
                .font(.system(size: app.resolvedIconType == "emoji" ? 34 : 26))
        } else if let data = app.iconDataValue, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "app")
                .foregroundColor(.wdMuted)
        }
    }

    private var mediaCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Medya")
                .font(.headline)
                .foregroundColor(.wdText)
            if let media = connection.media {
                Text(media.title?.isEmpty == false ? media.title ?? "" : "Bilinmeyen parça")
                    .font(.subheadline)
                    .foregroundColor(.wdText)
                    .lineLimit(1)
                Text(media.artist?.isEmpty == false ? media.artist ?? "" : "—")
                    .font(.caption)
                    .foregroundColor(.wdMuted)
                Slider(
                    value: Binding(
                        get: { displayedPosition(media) },
                        set: { value in
                            isDragging = true
                            pendingSeek = nil
                            seekPosition = value
                        }),
                    in: 0...max(media.duration, 0.001),
                    onEditingChanged: { editing in
                        if editing {
                            isDragging = true
                            pendingSeek = nil
                            seekPosition = min(max(media.position, 0), max(media.duration, 0.001))
                        } else {
                            let target = seekPosition
                            isDragging = false
                            pendingSeek = target
                            connection.seek(to: target)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                if pendingSeek == target {
                                    pendingSeek = nil
                                }
                            }
                        }
                    })
                    .tint(.wdAccent)
                HStack {
                    Text(formatTime(displayedPosition(media)))
                    Spacer()
                    Text(formatTime(media.duration))
                }
                .font(.caption2)
                .foregroundColor(.wdMuted)
                HStack(spacing: 22) {
                    mediaButton("backward.fill") { connection.mediaCommand("previous") }
                    mediaButton(media.playing ? "pause.fill" : "play.fill") {
                        connection.mediaCommand(media.playing ? "pause" : "play")
                    }
                    mediaButton("forward.fill") { connection.mediaCommand("next") }
                    Spacer()
                    Button {
                        connection.setVolume(media.muted == true ? 0.4 : 0.0)
                    } label: {
                        Image(systemName: media.muted == true ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .foregroundColor(.wdMuted)
                    }
                }
                .frame(minHeight: 44)
                Slider(
                    value: Binding(
                        get: { media.volume ?? 0.5 },
                        set: { connection.setVolume($0) }),
                    in: 0...1)
                .tint(.wdAccent)
            } else {
                Text("Şu an çalan bir şey yok.")
                    .font(.footnote)
                    .foregroundColor(.wdMuted)
                Button("Yenile") { connection.requestMediaState() }
                    .foregroundColor(.wdAccent)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
        .onChange(of: connection.media?.position) { newValue in
            if let pending = pendingSeek, let newValue, abs(newValue - pending) < 2.0 {
                pendingSeek = nil
            }
        }
    }

    private func displayedPosition(_ media: MediaState) -> Double {
        if isDragging {
            return seekPosition
        }
        if let pending = pendingSeek {
            return pending
        }
        return min(max(media.position, 0), max(media.duration, 0.001))
    }

    private func mediaButton(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.title3)
                .foregroundColor(.wdText)
                .frame(width: 44, height: 44)
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// "?" açıklama sayfası.
struct HelpSheet: View {
    let title: String
    let text: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.title3.bold())
                    .foregroundColor(.wdText)
                Text(text)
                    .font(.body)
                    .foregroundColor(.wdText)
                    .lineSpacing(4)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.wdSurface1.ignoresSafeArea())
    }
}
