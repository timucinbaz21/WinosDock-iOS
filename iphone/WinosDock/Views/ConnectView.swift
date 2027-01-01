import SwiftUI

/// QR okutma + mDNS keşfi + elle bağlantı (FAZ 1). iOS Ayarlar tarzı gruplanmış liste.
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
            Form {
                Section {
                    VStack(spacing: 8) {
                        Image("Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 88, height: 88)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        Text("WinosDock")
                            .font(.title3.bold())
                            .foregroundColor(.wdText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(statusText)
                            .font(.headline)
                            .foregroundColor(.wdText)
                        if connection.state == .connecting, let trying = connection.host {
                            Text("Denenen adres: \(trying)")
                                .font(.footnote)
                                .foregroundColor(.wdMuted)
                        }
                        if let error = connection.lastError {
                            Text(error)
                                .font(.footnote)
                                .foregroundColor(.wdWarning)
                        }
                        Text("Telefon ve bilgisayar aynı Wi-Fi ağında olmalı. Bağlantı wss:// ve sertifika parmak izi doğrulamasıyla kurulur.")
                            .font(.footnote)
                            .foregroundColor(.wdMuted)
                    }
                    .padding(.vertical, 2)
                }
                Section {
                    Text("Windows uygulamasında Cihaz ekranından QR oluştur ve buradan okut. Token tek kullanımlıktır ve 5 dakika geçerlidir.")
                        .font(.footnote)
                        .foregroundColor(.wdMuted)
                    Button {
                        showScanner = true
                    } label: {
                        Label("QR Okut", systemImage: "qrcode.viewfinder")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.wdAccent)
                } header: {
                    Text("QR ile eşleştir")
                }
                Section {
                    if discoverer.services.isEmpty {
                        HStack(spacing: 8) {
                            if discoverer.isSearching {
                                ProgressView()
                            }
                            Text(discoverer.isSearching ? "Aranıyor…" : "Cihaz bulunamadı. Aynı ağda olduğundan emin ol.")
                                .font(.footnote)
                                .foregroundColor(.wdMuted)
                        }
                    } else {
                        ForEach(discoverer.services) { service in
                            Button {
                                if let host = service.host, let port = service.port {
                                    let cleanHost = host.hasSuffix(".") ? String(host.dropLast()) : host
                                    connection.connectKnown(host: cleanHost, port: port)
                                }
                            } label: {
                                HStack {
                                    Image(systemName: "desktopcomputer")
                                        .foregroundColor(.wdAccent)
                                    Text(service.name)
                                        .foregroundColor(.wdText)
                                    Spacer()
                                    Text(service.host.map { "\($0):\(service.port ?? 0)" } ?? "çözümleniyor…")
                                        .font(.caption)
                                        .foregroundColor(.wdMuted)
                                }
                                .frame(minHeight: 40)
                            }
                        }
                    }
                } header: {
                    Text("Bulunan bilgisayarlar")
                }
                Section {
                    TextField("Sunucu adresi (192.168.1.10)", text: $host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Port", text: $portText)
                        .keyboardType(.numberPad)
                    TextField("Token (opsiyonel)", text: $token)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("Sertifika parmak izi (sha256:…)", text: $fingerprint)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        connection.connect(
                            host: host.trimmingCharacters(in: .whitespaces),
                            port: Int(portText) ?? ProtocolConstants.defaultPort,
                            token: token.isEmpty ? nil : token,
                            fingerprint: fingerprint.isEmpty ? nil : fingerprint)
                    } label: {
                        Text("Bağlan")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.wdAccent)
                    .disabled(host.isEmpty || fingerprint.isEmpty)
                } header: {
                    Text("Elle bağlan")
                }
            }
            .navigationTitle("Bağlan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                        .foregroundColor(.wdAccent)
                }
            }
        }
        .navigationViewStyle(.stack)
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
}
