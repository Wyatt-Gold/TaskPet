import UIKit
import FirebaseAuth

// Profile pictures live on UTCS web space. server/upload.php saves them, and
// they are served back as plain files from pfp/<uid>.jpg.
enum ProfilePhotoService {
    static let baseURL = "https://www.cs.utexas.edu/~wyatt/eoy"

    // Uploads the image as a JPEG and returns the URL to store in Firestore.
    // UTCS only accepts normal multipart form posts under 128 KB, so the photo
    // goes up as a form file field next to a "token" field.
    static func upload(_ image: UIImage) async throws -> String {
        guard let user = Auth.auth().currentUser,
              let jpeg = image.jpegData(compressionQuality: 0.7) else {
            throw URLError(.userAuthenticationRequired)
        }
        let token = try await user.getIDToken()
        let boundary = UUID().uuidString
        var body = Data()
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"token\"\r\n\r\n\(token)\r\n".data(using: .utf8)!)
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"photo.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(jpeg)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        var request = URLRequest(url: URL(string: "\(baseURL)/upload.php")!)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let (_, response) = try await URLSession.shared.upload(for: request, from: body)
        // a status code of 200 means success
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        // The ?v= suffix changes on every upload so a replaced photo is not
        // served from the URL cache.
        return "\(baseURL)/pfp/\(user.uid).jpg?v=\(Int(Date().timeIntervalSince1970))"
    }

    // Downloads an image, same idea as the class networking example.
    static func fetch(_ urlString: String) async -> UIImage? {
        guard let url = URL(string: urlString),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return UIImage(data: data)
    }

    // Center-crops to a square of `side` pixels, optionally clipped to a circle.
    // 300px keeps a JPEG around 20 to 60 KB, under the UTCS 128 KB cap, and is
    // still sharp for the 80pt avatar (240px on a 3x screen).
    static func square(_ image: UIImage, side: CGFloat = 300, circular: Bool = false) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = !circular
        let bounds = CGRect(x: 0, y: 0, width: side, height: side)
        return UIGraphicsImageRenderer(size: bounds.size, format: format).image { _ in
            if circular { UIBezierPath(ovalIn: bounds).addClip() }
            let scale = side / max(min(image.size.width, image.size.height), 1)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2,
                                  width: size.width, height: size.height))
        }
    }
}
