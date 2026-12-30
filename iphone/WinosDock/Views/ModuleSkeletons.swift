import SwiftUI

/// İkincil Ekran sekmesi — canlı yansıtma FAZ 3'te WebRTC ile bağlanır.
struct ScreenView: View {
    @State private var showHelp = false
    @State private var isMirroring = false

    var body: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            VStack(spacing: 16) {
                header
                VStack(spacing: 12) {
                    Image(systemName: "display")
                        .font(.system(size: 46))
                        .foregroundColor(.wdFaint)
                    Text("İkincil Ekran")
                        .font(.title3.bold())
                        .foregroundColor(.wdText)
                    Text("PC ekranını telefonunda göster ve dokunarak tıklama yap. Bu modül için WebRTC akışı gerekir; FAZ 3'te etkinleşir.")
                        .font(.footnote)
                        .foregroundColor(.wdMuted)
                        .multilineTextAlignment(.center)
                    Toggle("Ekran Yansıtma", isOn: $isMirroring)
                        .disabled(true)
                        .tint(.wdAccent)
                        .frame(maxWidth: 260)
                    Text("Bu modül ön planda kalmalı. Uygulama arka plana düşerse akış durur (iOS kısıtı).")
                        .font(.caption2)
                        .foregroundColor(.wdFaint)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .wdCard()
                Spacer()
            }
            .padding(16)
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Ekran", text: HelpTexts.screen)
        }
    }

    private var header: some View {
        HStack {
            Text("Ekran")
                .font(.title2.bold())
                .foregroundColor(.wdText)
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
}

/// Uzaktan Kontrol sekmesi — fare/klavye enjeksiyonu FAZ 4'te bağlanır.
struct ControlView: View {
    @State private var showHelp = false

    var body: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    Text("Kontrol")
                        .font(.title2.bold())
                        .foregroundColor(.wdText)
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
                VStack(spacing: 12) {
                    Image(systemName: "cursorarrow.rays")
                        .font(.system(size: 46))
                        .foregroundColor(.wdFaint)
                    Text("Uzaktan Kontrol")
                        .font(.title3.bold())
                        .foregroundColor(.wdText)
                    Text("Dokunmatik alan fare olur, sistem klavyesi metin gönderir. Bu modül FAZ 4'te etkinleşir.")
                        .font(.footnote)
                        .foregroundColor(.wdMuted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .wdCard()
                Spacer()
            }
            .padding(16)
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Kontrol", text: HelpTexts.control)
        }
    }
}

/// Kamera & Mikrofon sekmesi — WebRTC yayını FAZ 5'te bağlanır.
struct CameraView: View {
    @State private var showHelp = false

    var body: some View {
        ZStack {
            Color.wdBackground.ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    Text("Kamera")
                        .font(.title2.bold())
                        .foregroundColor(.wdText)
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
                VStack(spacing: 12) {
                    Image(systemName: "camera")
                        .font(.system(size: 46))
                        .foregroundColor(.wdFaint)
                    Text("Kamera & Mikrofon")
                        .font(.title3.bold())
                        .foregroundColor(.wdText)
                    Text("Telefon PC'nin kamerası, mikrofonu ve hoparlörü olur. Bu modül FAZ 5'te etkinleşir; gerekli açıklamalar zaten Info.plist'te tanımlı.")
                        .font(.footnote)
                        .foregroundColor(.wdMuted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .wdCard()
                Spacer()
            }
            .padding(16)
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet(title: "Kamera", text: HelpTexts.camera)
        }
    }
}
