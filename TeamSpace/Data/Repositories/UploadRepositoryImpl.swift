import Foundation
import UniformTypeIdentifiers

final class UploadRepositoryImpl: UploadRepository, @unchecked Sendable {
    private let client: APIClient
    private let directory: URL

    init(client: APIClient, directory: URL = FileManager.default.temporaryDirectory.appendingPathComponent("Attachments", isDirectory: true)) {
        self.client = client
        self.directory = directory
    }

    func upload(fileName: String, data: Data) async throws -> FileAttachment {
        let mimeType = UTType(filenameExtension: (fileName as NSString).pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let file = MultipartFile(filename: fileName, mimeType: mimeType, data: data)
        do {
            let uploaded = try await client.request(Endpoint(method: .post, path: "uploads", file: file), as: ServerUploadedDTO.self)
            return FileAttachment(
                name: uploaded.filename ?? fileName,
                sizeText: FileAttachment.sizeText(uploaded.size ?? data.count),
                fileId: uploaded.id
            )
        } catch let error as NetworkError {
            throw error.asAppError
        }
    }

    func download(id: String, filename: String) async throws -> URL {
        let data: Data
        do {
            data = try await client.data(Endpoint(method: .get, path: "uploads/\(id)"))
        } catch let error as NetworkError {
            throw error.asAppError
        }
        // 같은 이름 파일이 겹치지 않게 id 폴더에 저장해요.
        let folder = directory.appendingPathComponent(id, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(Self.safeName(filename))
        try data.write(to: url, options: .atomic)
        return url
    }

    /// 경로 문자를 빼요. 비면 "file"
    static func safeName(_ filename: String) -> String {
        let cleaned = filename
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty || cleaned.hasPrefix(".") ? "file" + cleaned : cleaned
    }
}

/// POST /uploads 응답 `{id, url, filename, size}` — id 는 숫자로 올 수도 있어요.
struct ServerUploadedDTO: Decodable {
    let id: String
    let filename: String?
    let size: Int?

    private enum CodingKeys: String, CodingKey { case id, filename, size }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let text = try? container.decode(String.self, forKey: .id) {
            id = text
        } else {
            id = String(try container.decode(Int.self, forKey: .id))
        }
        filename = try? container.decodeIfPresent(String.self, forKey: .filename)
        size = try? container.decodeIfPresent(Int.self, forKey: .size)
    }
}
