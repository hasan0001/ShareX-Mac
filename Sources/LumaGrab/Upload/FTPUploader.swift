import AppKit
import Foundation

/// Uploads images to an FTP server.
/// macOS's URLSession dropped reliable FTP upload support, so this shells out to
/// `curl` (always present on macOS) which performs a proper STOR.
final class FTPUploader: ImageUploader {
    let name = "FTP"

    var host:       String { AppSettings.shared.ftpHost }
    var port:       Int    { AppSettings.shared.ftpPort }
    var username:   String { AppSettings.shared.ftpUsername }
    var password:   String { AppSettings.shared.ftpPassword }
    var remotePath: String { AppSettings.shared.ftpRemotePath }
    var baseURL:    String { AppSettings.shared.ftpBaseURL }

    func upload(image: NSImage) async throws -> UploadResult {
        guard !host.isEmpty, !username.isEmpty else { throw UploaderError.missingCredentials }
        guard let data = image.pngData() else { throw UploaderError.noData }

        let filename = "LumaGrab_\(Int(Date().timeIntervalSince1970)).png"
        let path     = remotePath.hasSuffix("/") ? remotePath + filename : remotePath + "/" + filename
        let portPart = port == 21 ? "" : ":\(port)"
        let ftpURL   = "ftp://\(host)\(portPart)\(path)"

        // Write image to a temp file for curl to upload.
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try data.write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        try await runCurlUpload(localFile: tmp, ftpURL: ftpURL)

        // Build the public URL.
        let base = baseURL.isEmpty ? "http://\(host)\(path)" : baseURL
        let publicURLString = baseURL.isEmpty
            ? base
            : (base.hasSuffix("/") ? base : base + "/") + filename
        guard let publicURL = URL(string: publicURLString) else { throw UploaderError.invalidResponse }
        return UploadResult(url: publicURL)
    }

    private func runCurlUpload(localFile: URL, ftpURL: String) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            guard !username.contains(where: { $0.isNewline }),
                  !password.contains(where: { $0.isNewline }) else {
                cont.resume(throwing: UploaderError.apiError("FTP credentials cannot contain newlines."))
                return
            }
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
            proc.arguments = [
                "--config", "-",
                "--silent", "--show-error", "--fail",
                "--ftp-create-dirs",
                "--upload-file", localFile.path,
                ftpURL,
            ]
            let inputPipe = Pipe()
            proc.standardInput = inputPipe
            let errPipe = Pipe()
            proc.standardError = errPipe
            proc.terminationHandler = { p in
                if p.terminationStatus == 0 {
                    cont.resume(returning: ())
                } else {
                    let msg = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(),
                                     encoding: .utf8) ?? "curl exit \(p.terminationStatus)"
                    cont.resume(throwing: UploaderError.apiError(msg.trimmingCharacters(in: .whitespacesAndNewlines)))
                }
            }
            do {
                try proc.run()
                let escaped = "\(username):\(password)"
                    .replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"")
                inputPipe.fileHandleForWriting.write(Data("user = \"\(escaped)\"\n".utf8))
                try? inputPipe.fileHandleForWriting.close()
            } catch {
                cont.resume(throwing: error)
            }
        }
    }
}
