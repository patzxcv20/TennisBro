import SwiftUI

struct NameSetupView: View {
    @AppStorage("playerName") private var savedName = ""
    @State private var name = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            Image(systemName: "tennisball.fill")
                .font(.system(size: 72))
                .foregroundStyle(.green)

            Text("Welcome to TennisBro")
                .font(.title.bold())

            Text("What's your name?")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            TextField("Your Name", text: $name)
                .textContentType(.name)
                .font(.title3)
                .multilineTextAlignment(.center)
                .padding()
                .background(.gray.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 40)
                .focused($isFocused)

            Button {
                savedName = name.trimmingCharacters(in: .whitespaces)
            } label: {
                Text("Continue")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.green.gradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            .padding(.horizontal)

            Spacer()
            Spacer()
        }
        .onAppear { isFocused = true }
    }
}
