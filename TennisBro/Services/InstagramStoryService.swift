import UIKit

enum InstagramStoryService {
    // TODO: Replace with your Facebook App ID from https://developers.facebook.com
    static let facebookAppID = "902235429183277"

    static var isInstagramAvailable: Bool {
        guard let url = URL(string: "instagram-stories://share") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    static func share(backgroundImage: UIImage, stickerImage: UIImage) {
        guard let url = URL(string: "instagram-stories://share") else { return }

        var items: [[String: Any]] = []
        var pasteboardItem: [String: Any] = [:]

        pasteboardItem["com.instagram.sharedSticker.appID"] = facebookAppID

        if let bgData = backgroundImage.jpegData(compressionQuality: 0.9) {
            pasteboardItem["com.instagram.sharedSticker.backgroundImage"] = bgData
        }
        if let stickerData = stickerImage.pngData() {
            pasteboardItem["com.instagram.sharedSticker.stickerImage"] = stickerData
        }

        items.append(pasteboardItem)

        let options: [UIPasteboard.OptionsKey: Any] = [
            .expirationDate: Date().addingTimeInterval(300)
        ]
        UIPasteboard.general.setItems(items, options: options)

        UIApplication.shared.open(url)
    }
}
