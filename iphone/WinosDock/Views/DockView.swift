import SwiftUI
import UIKit

/// Dock sekmesi: iOS ana ekran gibi 1:1 kare simgeler. Simgeler ekrana otomatik sığar; uygulama
/// sayısı artınca simgeler küçülür ve sütun sayısı artar, böylece tüm simgeler tek ekranda görünür.
/// Altta medya çubuğu otomatik aşağıdadır; tutamaca tek dokunma yukarı kaydırır ve çalan parça
/// kontrolleri şeffaf (cam) olarak Dock'un üzerine gelir. Uygulamaya çift dokunma PC'de açar.
struct DockView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @Binding var showConnect: Bool
    @State private var showHelp = false
    @State private var mediaExpanded = false
    @State private var isDragging = false
    @State private var seekPosition: Double = 0
    @State private var pendingSeek: Double?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                Color.wdBackground.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        if connection.state != .paired {
                            offlineCard
                        } else {
                            appGrid(
                                availableWidth: max(200, geo.size.width - 40),
                                availableHeight: max(200, geo.size.height - 236))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 92)
                }
                mediaSheet
            }
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Dock", text: HelpTexts.dock)
        }
        .onAppear {
            mediaExpanded = false
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                Text("Dock")
                    .font(.largeTitle.bold())
                    .foregroundColor(.wdText)
                Spacer()
                Button {
                    showHelp = true
                } label: {
                    Image(systemName: "questionmark.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .wdHeaderIcon()
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 6) {
                Circle()
                    .fill(connection.state == .paired ? Color.wdSuccess : Color.wdMuted)
                    .frame(width: 7, height: 7)
                Text(connection.state == .paired ? "Bağlı: \(connection.host ?? "")" : "Bağlı değil")
                    .font(.footnote)
                    .foregroundColor(.wdMuted)
            }
        }
    }

    private var offlineCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "wifi")
                .font(.system(size: 30, weight: .semibold))
                .foregroundColor(.wdAccent)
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
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(.wdAccent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
    }

    private struct DockGridMetrics {
        let columns: Int
        let iconSize: CGFloat
        let columnSpacing: CGFloat
        let rowSpacing: CGFloat
    }

    /// Uygulama sayısına ve ekran boyutuna göre simgelerin hepsi ekrana sığacak düzeni seçer.
    private func dockGridMetrics(count: Int, width: CGFloat, height: CGFloat) -> DockGridMetrics {
        let rowSpacing: CGFloat = 14
        let labelHeight: CGFloat = 26
        var best = DockGridMetrics(columns: 4, iconSize: 0, columnSpacing: 16, rowSpacing: rowSpacing)
        guard count > 0 else { return best }
        for columns in 4...10 {
            let columnSpacing: CGFloat = columns <= 6 ? 16 : 10
            let rows = Int(ceil(Double(count) / Double(columns)))
            let widthSize = (width - CGFloat(columns - 1) * columnSpacing) / CGFloat(columns)
            let heightSize = (height - CGFloat(rows - 1) * rowSpacing) / CGFloat(rows) - labelHeight
            let size = max(0, min(widthSize, heightSize))
            if size > best.iconSize {
                best = DockGridMetrics(columns: columns, iconSize: size, columnSpacing: columnSpacing, rowSpacing: rowSpacing)
            }
            // Az sütunla (büyük simgeyle) rahat sığıyorsa onu seç; sığmıyorsa sütun artır.
            if size >= 64 {
                break
            }
        }
        return best
    }

    private func appGrid(availableWidth: CGFloat, availableHeight: CGFloat) -> some View {
        let apps = connection.dockApps
        let metrics = dockGridMetrics(count: apps.count, width: availableWidth, height: availableHeight)
        let columns = Array(repeating: GridItem(.flexible(), spacing: metrics.columnSpacing), count: metrics.columns)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Kısayollar")
                .font(.footnote.weight(.semibold))
                .foregroundColor(.wdMuted)
                .textCase(.uppercase)
            if apps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 30))
                        .foregroundColor(.wdFaint)
                    Text("Henüz kısayol yok")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.wdText)
                    Text("Windows'ta Dock ekranından uygulama ekleyince burada görünür.")
                        .font(.footnote)
                        .foregroundColor(.wdMuted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .wdCard()
            } else {
                LazyVGrid(columns: columns, spacing: metrics.rowSpacing) {
                    ForEach(apps) { app in
                        appTile(app, iconSize: max(18, metrics.iconSize))
                    }
                }
            }
            Text("Uygulamayı PC'de açmak için simgeye çift dokun.")
                .font(.caption2)
                .foregroundColor(.wdFaint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func appTile(_ app: DockApp, iconSize: CGFloat) -> some View {
        let radius = max(9, iconSize * 0.22)
        return VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.wdSurface1)
                appIcon(app, fontSize: iconSize * 0.42)
                    .padding(iconSize * 0.14)
            }
            .frame(width: iconSize, height: iconSize)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: Color.black.opacity(0.12), radius: 4, x: 0, y: 2)
            Text(app.name)
                .font(.caption2)
                .foregroundColor(.wdText)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            connection.launch(appId: app.id)
        }
    }

    @ViewBuilder
    private func appIcon(_ app: DockApp, fontSize: CGFloat) -> some View {
        if app.resolvedIconType == "emoji" {
            Text(app.icon ?? "•")
                .font(.system(size: fontSize))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundColor(.wdText)
        } else if let data = app.iconDataValue, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "app")
                .foregroundColor(.wdMuted)
        }
    }

    // MARK: - Medya çubuğu (alttan açılır, şeffaf cam)

    private var mediaSheet: some View {
        VStack(spacing: 0) {
            if mediaExpanded {
                mediaControls
                    .padding(.horizontal, 18)
                    .padding(.top, 2)
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }
            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    mediaExpanded.toggle()
                }
            } label: {
                VStack(spacing: 4) {
                    Capsule()
                        .fill(Color.wdMuted.opacity(0.75))
                        .frame(width: 40, height: 5)
                    if mediaExpanded {
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.wdMuted)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, mediaExpanded ? 6 : 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .background(
            Group {
                if mediaExpanded {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 0.5))
                        .shadow(color: Color.black.opacity(0.22), radius: 18, x: 0, y: 8)
                } else {
                    Color.clear
                }
            }
        )
        .padding(.horizontal, mediaExpanded ? 10 : 0)
        .padding(.bottom, mediaExpanded ? 10 : 0)
    }

    private var mediaControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let media = connection.media {
                HStack(alignment: .top, spacing: 12) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.wdAccent.opacity(0.18))
                        .frame(width: 44, height: 44)
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.wdAccent))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(media.title?.isEmpty == false ? media.title ?? "" : "Bilinmeyen parça")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.wdText)
                            .lineLimit(1)
                        Text(media.artist?.isEmpty == false ? media.artist ?? "" : "—")
                            .font(.caption)
                            .foregroundColor(.wdMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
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
                .font(.caption2.monospacedDigit())
                .foregroundColor(.wdMuted)
                HStack(spacing: 28) {
                    Spacer()
                    mediaButton("backward.fill", size: 22) { connection.mediaCommand("previous") }
                    mediaButton(media.playing ? "pause.fill" : "play.fill", size: 30) {
                        connection.mediaCommand(media.playing ? "pause" : "play")
                    }
                    mediaButton("forward.fill", size: 22) { connection.mediaCommand("next") }
                    Spacer()
                }
                HStack(spacing: 10) {
                    Button {
                        connection.setVolume(media.muted == true ? 0.4 : 0.0)
                    } label: {
                        Image(systemName: media.muted == true ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.footnote)
                            .foregroundColor(.wdText)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    Slider(
                        value: Binding(
                            get: { media.volume ?? 0.5 },
                            set: { connection.setVolume($0) }),
                        in: 0...1)
                    .tint(.wdAccent)
                }
            } else {
                HStack {
                    Image(systemName: "music.note")
                        .foregroundColor(.wdMuted)
                    Text("Şu an çalan bir şey yok.")
                        .font(.footnote)
                        .foregroundColor(.wdMuted)
                    Spacer()
                    Button("Yenile") { connection.requestMediaState() }
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.wdAccent)
                        .frame(minHeight: 36)
                }
            }
        }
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

    private func mediaButton(_ systemName: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .semibold))
                .foregroundColor(.wdText)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func formatTime(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
