import SwiftUI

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
