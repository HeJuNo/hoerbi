import SwiftUI

struct LoginView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 20) {
                    Spacer(minLength: 0)
                    Image("AppLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
                        .accessibilityHidden(true)

                    VStack(spacing: 6) {
                        Text("Hörbi")
                            .font(.largeTitle.bold())
                        Text("Verbrauch, Guthaben und Tarif auf einen Blick.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if let error = model.errorMessage {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .accessibilityHidden(true)
                            Text(error)
                                .multilineTextAlignment(.leading)
                        }
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    Button {
                        model.signIn()
                    } label: {
                        HStack(spacing: 8) {
                            if model.isSigningIn {
                                ProgressView()
                                    .tint(.white)
                                Text("Anmeldung läuft …")
                            } else {
                                Text("Mit Hörbi anmelden")
                            }
                        }
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(Color.horbiButtonFill)
                    .disabled(model.isSigningIn)

                    Text("Du wirst zur Anmeldung auf auth.hoerbi.at weitergeleitet und meldest dich mit E-Mail und Passwort deines Hörbi-Kontos an.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height)
            }
        }
        .background(Color(.systemBackground))
    }
}
