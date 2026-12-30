import SwiftUI

/// QR okutma + mDNS keşfi + elle bağlantı (FAZ 1).
struct ConnectView: View {
    @EnvironmentObject private var connection: ConnectionManager
    @Environment(\.dismiss) private var dismiss
    @StateObject private var discoverer = MdnsDiscoverer()
    @State private var showScanner = false
    @State private var host = ""
    @State private var portText = String(ProtocolConstants.defaultPort)
    @State private var token = ""
    @State private var fingerprint = ""

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statusCard
                    qrCard
                    discoveredCard
                    manualCard
                }
                .padding(16)
            }
            .background(Color.wdBackground.ignoresSafeArea())
            .navigationTitle("Bağlan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundColor(.wdAccent)
                }
            }
        }
        .sheet(isPresented: $showScanner) {
            QrScannerView { code in
                showScanner = false
                if let payload = PairingPayload.parse(code) {
                    connection.pair(payload: payload)
                } else {
                    connection.connect(host: host, port: Int(portText) ?? ProtocolConstants.defaultPort, token: nil, fingerprint: nil)
                }
            }
        }
        .onAppear { discoverer.start() }
        .onDisappear { discoverer.stop() }
        .onChange(of: connection.state) { newValue in
            if newValue == .paired { dismiss() }
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(statusText)
                .font(.headline)
                .foregroundColor(.wdText)
            if let error = connection.lastError {
                Text(error)
                    .font(.footnote)
                    .foregroundColor(.wdWarning)
            }
            Text("Telefon ve bilgisayar aynı Wi-Fi ağında olmalı. Bağlantı wss:// ve sertifika parmak izi doğrulamasıyla kurulur.")
                .font(.footnote)
                .foregroundColor(.wdMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
    }

    private var statusText: String {
        switch connection.state {
        case .paired:
            return "Bağlı: \(connection.host ?? "")"
        case .connected:
            return "Sunucuya ulaşıldı, eşleştirme bekleniyor…"
        case .connecting:
            return "Bağlanıyor…"
        case .failed(let message):
            return "Hata: \(message)"
        case .disconnected:
            return "Bağlı değil"
        }
    }

    private var qrCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("QR ile eşleştir")
                .font(.headline)
                .foregroundColor(.wdText)
            Text("Windows uygulamasında Cihaz ekranından QR oluştur ve buradan okut. Token tek kullanımlıktır ve 5 dakika geçerlidir.")
                .font(.footnote)
                .foregroundColor(.wdMuted)
            Button {
                showScanner = true
            } label: {
                Label("QR Okut", systemImage: "qrcode.viewfinder")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(.wdAccent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
    }

    private var discoveredCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Bulunan bilgisayarlar")
                    .font(.headline)
                    .foregroundColor(.wdText)
                Spacer()
                if discoverer.isSearching {
                    ProgressView()
                        .tint(.wdAccent)
                }
            }
            if discoverer.services.isEmpty {
                Text(discoverer.isSearching ? "Aranıyor…" : "Cihaz bulunamadı. Aynı ağda olduğundan emin ol.")
                    .font(.footnote)
                    .foregroundColor(.wdMuted)
            } else {
                ForEach(discoverer.services) { service in
                    Button {
                        if let host = service.host, let port = service.port {
                            let cleanHost = host.hasSuffix(".") ? String(host.dropLast()) : host
                            connection.connectKnown(host: cleanHost, port: port)
                        }
                    } label: {
                        HStack {
                            Text(service.name)
                                .foregroundColor(.wdText)
                            Spacer()
                            Text(service.host.map { "\($0):\(service.port ?? 0)" } ?? "çözümleniyor…")
                                .font(.caption)
                                .foregroundColor(.wdMuted)
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
    }

    private var manualCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Elle bağlan")
                .font(.headline)
                .foregroundColor(.wdText)
            TextField("Sunucu adresi (192.168.1.10)", text: $host)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .wdField()
            TextField("Port", text: $portText)
                .keyboardType(.numberPad)
                .wdField()
            TextField("Token (opsiyonel)", text: $token)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .wdField()
            TextField("Sertifika parmak izi (sha256:…)", text: $fingerprint)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .wdField()
            Button {
                connection.connect(
                    host: host.trimmingCharacters(in: .whitespaces),
                    port: Int(portText) ?? ProtocolConstants.defaultPort,
                    token: token.isEmpty ? nil : token,
                    fingerprint: fingerprint.isEmpty ? nil : fingerprint)
            } label: {
                Text("Bağlan")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(.wdAccent)
            .disabled(host.isEmpty || fingerprint.isEmpty)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wdCard()
    }
}

private extension View {
    func wdField() -> some View {
        self
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.wdSurface2))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.wdBorder, lineWidth: 1))
            .foregroundColor(.wdText)
    }
}
