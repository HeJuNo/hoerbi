import SwiftUI

struct LoginView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("Hörbi")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(Color.horbiPurple)
            Text("Daten, Minuten/SMS, Guthaben und Tarif auf einen Blick.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            if let error = model.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }

            Button {
                model.signIn()
            } label: {
                HStack(spacing: 8) {
                    if model.isSigningIn { ProgressView().tint(.white) }
                    Text("Anmelden").bold()
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.horbiPurple)
            .disabled(model.isSigningIn)

            Text("Anmeldung mit deinem Hörbi-Konto (E-Mail und Passwort).")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding(24)
    }
}
