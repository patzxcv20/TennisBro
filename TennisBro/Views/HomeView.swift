import SwiftUI

struct HomeView: View {
    @State private var showMatchSetup = false
    @State private var showRally = false
    @State private var showHistory = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                // App Logo
                VStack(spacing: 8) {
                    Image(systemName: "tennisball.fill")
                        .font(.system(size: 72))
                        .foregroundStyle(.green)
                    Text("TennisBro")
                        .font(.largeTitle.bold())
                    Text("Score. Connect. Compete.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Main Actions
                VStack(spacing: 16) {
                    Button {
                        showMatchSetup = true
                    } label: {
                        Label("Single Match", systemImage: "sportscourt.fill")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.green.gradient)
                            .foregroundStyle(.white)
                            .font(.title3.bold())
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    Button {
                        showRally = true
                    } label: {
                        Label("Knock (Rally)", systemImage: "arrow.left.arrow.right")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.orange.gradient)
                            .foregroundStyle(.white)
                            .font(.title3.bold())
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(.horizontal)

                Spacer()

                // History
                Button {
                    showHistory = true
                } label: {
                    Label("Match History", systemImage: "clock.arrow.circlepath")
                        .foregroundStyle(.primary)
                }
                .padding(.bottom, 24)
            }
            .navigationDestination(isPresented: $showMatchSetup) {
                MatchSetupView()
            }
            .navigationDestination(isPresented: $showRally) {
                RallyView()
            }
            .navigationDestination(isPresented: $showHistory) {
                MatchHistoryView()
            }
        }
    }
}

#Preview {
    HomeView()
}
