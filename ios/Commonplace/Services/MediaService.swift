import Foundation
import UIKit
import Supabase

/// Uploads user media to Supabase Storage.
enum MediaService {
    /// Uploads a JPEG under "<uid>/<uuid>.jpg" in the `photos` bucket and returns the path.
    static func uploadPhoto(_ image: UIImage) async throws -> String {
        guard let uid = await Supa.currentUserID() else {
            throw MediaError.notAuthenticated
        }
        let resized = image.downscaled(maxDimension: 1600)
        guard let data = resized.jpegData(compressionQuality: 0.8) else {
            throw MediaError.encodingFailed
        }
        let path = "\(uid.uuidString)/\(UUID().uuidString).jpg"
        _ = try await Supa.client.storage
            .from("photos")
            .upload(path: path, file: data, options: FileOptions(contentType: "image/jpeg", upsert: false))
        return path
    }

    enum MediaError: LocalizedError {
        case notAuthenticated, encodingFailed
        var errorDescription: String? {
            switch self {
            case .notAuthenticated: return "You must be signed in to upload photos."
            case .encodingFailed: return "Could not process that image."
            }
        }
    }
}

private extension UIImage {
    /// Proportionally downscales so the longest edge is at most `maxDimension`.
    func downscaled(maxDimension: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return self }
        let scale = maxDimension / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}
