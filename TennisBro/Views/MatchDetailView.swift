import SwiftUI
import PhotosUI
import Photos

struct MatchDetailView: View {
    let match: Match

    @State private var showPhotoPicker = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showSaveSuccess = false
    @State private var showSaveError = false
    @State private var isSaving = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Winner
                VStack(spacing: 8) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.yellow)
                    Text(match.winner == 1 ? match.player1Display : match.player2Display)
                        .font(.title2.bold())
                    Text("Winner")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top)

                // Score Summary
                VStack(spacing: 12) {
                    Text("Score")
                        .font(.headline)

                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(match.player1Display)
                                .font(.subheadline)
                                .fontWeight(match.winner == 1 ? .bold : .regular)
                            Text(match.player2Display)
                                .font(.subheadline)
                                .fontWeight(match.winner == 2 ? .bold : .regular)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        let g1 = match.gamesPlayer1
                        let g2 = match.gamesPlayer2
                        ForEach(0..<g1.count, id: \.self) { i in
                            VStack(spacing: 4) {
                                Text("\(g1[i])")
                                    .fontWeight(g1[i] > g2[i] ? .bold : .regular)
                                Text("\(g2[i])")
                                    .fontWeight(g2[i] > g1[i] ? .bold : .regular)
                            }
                            .frame(width: 36)
                            .font(.title3.monospacedDigit())
                        }
                    }
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal)

                // Match Info
                VStack(spacing: 16) {
                    Text("Match Details")
                        .font(.headline)

                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 16) {
                        infoCard(icon: "sportscourt.fill", title: "Type", value: match.matchType)
                        infoCard(icon: "trophy.fill", title: "Format", value: match.matchFormat)
                        infoCard(icon: "clock.fill", title: "Duration", value: match.durationFormatted)
                        infoCard(icon: "calendar", title: "Date", value: match.startTime.formatted(date: .abbreviated, time: .shortened))
                    }
                }
                .padding(.horizontal)

                // Fitness Data
                if match.totalCalories != nil || match.avgHeartRate != nil {
                    VStack(spacing: 16) {
                        Text("Fitness Summary")
                            .font(.headline)

                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: 16) {
                            if let cal = match.totalCalories {
                                infoCard(icon: "flame.fill", title: "Calories", value: "\(Int(cal)) kcal", color: .orange)
                            }
                            if let avgHR = match.avgHeartRate {
                                infoCard(icon: "heart.fill", title: "Avg HR", value: "\(Int(avgHR)) bpm", color: .red)
                            }
                            if let maxHR = match.maxHeartRate {
                                infoCard(icon: "heart.fill", title: "Max HR", value: "\(Int(maxHR)) bpm", color: .red)
                            }
                        }
                    }
                    .padding(.horizontal)
                }

                // Save with Watermark
                Button {
                    showPhotoPicker = true
                } label: {
                    Label("Save with Watermark", systemImage: "photo.badge.arrow.down.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            LinearGradient(
                                colors: [.green, .teal],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(isSaving)
                .padding(.horizontal)
            }
            .padding(.bottom, 24)
        }
        .navigationTitle("Match Detail")
        .navigationBarTitleDisplayMode(.inline)
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhotoItem, matching: .images)
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await saveWithWatermark(item: newItem)
                selectedPhotoItem = nil
            }
        }
        .alert("Saved!", isPresented: $showSaveSuccess) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Photo with match stats has been saved to your Camera Roll.")
        }
        .alert("Save Failed", isPresented: $showSaveError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Could not save the photo. Please check that TennisBro has permission to access your photo library.")
        }
    }

    private func saveWithWatermark(item: PhotosPickerItem) async {
        isSaving = true
        defer { isSaving = false }

        guard let data = try? await item.loadTransferable(type: Data.self),
              let bgImage = UIImage(data: data) else {
            showSaveError = true
            return
        }

        let stickerView = MatchStatsStickerView(match: match)
        let renderer = ImageRenderer(content: stickerView)
        renderer.scale = 3
        guard let stickerImage = renderer.uiImage else {
            showSaveError = true
            return
        }

        // Composite sticker on top of background image
        let bgSize = bgImage.size
        let uiRenderer = UIGraphicsImageRenderer(size: bgSize)
        let composited = uiRenderer.image { _ in
            bgImage.draw(in: CGRect(origin: .zero, size: bgSize))

            let stickerSize = stickerImage.size
            let scale = min(bgSize.width * 0.85 / stickerSize.width, 1.0)
            let scaledW = stickerSize.width * scale
            let scaledH = stickerSize.height * scale
            let x = (bgSize.width - scaledW) / 2
            let y = bgSize.height - scaledH - bgSize.height * 0.05
            stickerImage.draw(in: CGRect(x: x, y: y, width: scaledW, height: scaledH))
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: composited)
            }
            showSaveSuccess = true
        } catch {
            showSaveError = true
        }
    }

    private func infoCard(icon: String, title: String, value: String, color: Color = .green) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.bold())
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
