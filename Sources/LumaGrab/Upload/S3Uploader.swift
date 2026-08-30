import AppKit
import CryptoKit
import Foundation

/// Uploads to Amazon S3 or any S3-compatible service (Cloudflare R2, Backblaze B2,
/// MinIO, DigitalOcean Spaces, Wasabi…) using AWS Signature Version 4.
final class S3Uploader: ImageUploader {
    let name = "Amazon S3"

    var bucket:    String { AppSettings.shared.s3Bucket }
    var region:    String { AppSettings.shared.s3Region.isEmpty ? "us-east-1" : AppSettings.shared.s3Region }
    var accessKey: String { AppSettings.shared.s3AccessKey }
    var secretKey: String { AppSettings.shared.s3SecretKey }
    var endpoint:  String { AppSettings.shared.s3Endpoint }   // empty = AWS default
    var customDomain: String { AppSettings.shared.s3CustomDomain }   // CDN host for public URL
    var prefix:    String { AppSettings.shared.s3Prefix }
    var acl:       String { AppSettings.shared.s3ACL }        // empty = don't send (default)

    func upload(image: NSImage) async throws -> UploadResult {
        guard !bucket.isEmpty else { throw UploaderError.apiError("S3 bucket name is empty (Settings → Uploaders → Amazon S3).") }
        guard !accessKey.isEmpty, !secretKey.isEmpty else { throw UploaderError.missingCredentials }
        guard let data = image.pngData() else { throw UploaderError.noData }

        // Object key: <prefix>/LumaGrab_<timestamp>.png
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        var key = prefix.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !key.isEmpty { key += "/" }
        key += "LumaGrab_\(fmt.string(from: Date())).png"

        // Host: virtual-hosted-style for AWS, or the custom endpoint host for S3-compatible.
        let host: String
        let usePathStyle: Bool
        if endpoint.isEmpty {
            host = "\(bucket).s3.\(region).amazonaws.com"
            usePathStyle = false
        } else {
            // Strip scheme if the user pasted one.
            host = endpoint.replacingOccurrences(of: "https://", with: "")
                           .replacingOccurrences(of: "http://", with: "")
                           .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            usePathStyle = true   // most S3-compatible endpoints use <endpoint>/<bucket>/<key>
        }

        // Canonical URI (path). Each segment percent-encoded per AWS rules.
        let encodedKey = key.split(separator: "/", omittingEmptySubsequences: false)
            .map { Self.uriEncode(String($0), encodeSlash: true) }
            .joined(separator: "/")
        let canonicalURI = usePathStyle ? "/\(bucket)/\(encodedKey)" : "/\(encodedKey)"

        guard let url = URL(string: "https://\(host)\(canonicalURI)") else {
            throw UploaderError.apiError("Could not build S3 URL for host \(host)")
        }

        // Timestamps (UTC).
        let now = Date()
        let amzFmt = DateFormatter()
        amzFmt.locale = Locale(identifier: "en_US_POSIX")
        amzFmt.timeZone = TimeZone(identifier: "UTC")
        amzFmt.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let amzDate = amzFmt.string(from: now)
        let dateStamp = String(amzDate.prefix(8))

        let payloadHash = SHA256.hash(data: data).hex

        // Headers we will sign. Keep this set exactly in sync with what we send.
        var signedHeaderMap: [String: String] = [
            "host": host,
            "x-amz-content-sha256": payloadHash,
            "x-amz-date": amzDate,
            "content-type": "image/png",
        ]
        if !acl.isEmpty { signedHeaderMap["x-amz-acl"] = acl }

        let sortedKeys = signedHeaderMap.keys.sorted()
        let canonicalHeaders = sortedKeys.map { "\($0):\(signedHeaderMap[$0]!.trimmingCharacters(in: .whitespaces))\n" }.joined()
        let signedHeaders = sortedKeys.joined(separator: ";")

        let canonicalRequest = [
            "PUT",
            canonicalURI,
            "",                       // canonical query string (none)
            canonicalHeaders,
            signedHeaders,
            payloadHash,
        ].joined(separator: "\n")

        let credentialScope = "\(dateStamp)/\(region)/s3/aws4_request"
        let stringToSign = [
            "AWS4-HMAC-SHA256",
            amzDate,
            credentialScope,
            SHA256.hash(data: Data(canonicalRequest.utf8)).hex,
        ].joined(separator: "\n")

        // Derive signing key.
        func hmac(_ key: Data, _ msg: String) -> Data {
            Data(HMAC<SHA256>.authenticationCode(for: Data(msg.utf8), using: SymmetricKey(data: key)))
        }
        let kDate    = hmac(Data("AWS4\(secretKey)".utf8), dateStamp)
        let kRegion  = hmac(kDate, region)
        let kService = hmac(kRegion, "s3")
        let kSigning = hmac(kService, "aws4_request")
        let signature = hmac(kSigning, stringToSign).hex

        let authorization = "AWS4-HMAC-SHA256 "
            + "Credential=\(accessKey)/\(credentialScope), "
            + "SignedHeaders=\(signedHeaders), "
            + "Signature=\(signature)"

        // Build the request, sending EXACTLY the signed headers (plus Authorization).
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.httpBody = data
        request.setValue("image/png", forHTTPHeaderField: "Content-Type")
        request.setValue(amzDate, forHTTPHeaderField: "x-amz-date")
        request.setValue(payloadHash, forHTTPHeaderField: "x-amz-content-sha256")
        if !acl.isEmpty { request.setValue(acl, forHTTPHeaderField: "x-amz-acl") }
        request.setValue(authorization, forHTTPHeaderField: "Authorization")
        // Note: URLSession sets Host automatically from the URL; we sign the same value.

        let (respData, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw UploaderError.invalidResponse }

        guard (200...299).contains(http.statusCode) else {
            // Surface the real S3 error so the user knows WHY it failed.
            let body = String(data: respData, encoding: .utf8) ?? ""
            let code = Self.xmlValue("Code", in: body) ?? "HTTP \(http.statusCode)"
            let msg  = Self.xmlValue("Message", in: body) ?? body
            throw UploaderError.apiError("S3 \(code): \(msg)")
        }

        // Public URL - use the custom domain (CDN) if set, otherwise the bucket host.
        let publicURLString: String
        if !customDomain.isEmpty {
            let domain = customDomain
                .replacingOccurrences(of: "https://", with: "")
                .replacingOccurrences(of: "http://", with: "")
                .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            // Custom domain maps to the object key directly (no bucket segment).
            publicURLString = "https://\(domain)/\(encodedKey)"
        } else {
            publicURLString = "https://\(host)\(canonicalURI)"
        }
        let publicURL = URL(string: publicURLString) ?? URL(string: "https://\(host)\(canonicalURI)")!
        return UploadResult(url: publicURL)
    }

    // MARK: - Helpers

    /// AWS URI encoding: unreserved chars stay; everything else %XX. Optionally keep '/'.
    static func uriEncode(_ s: String, encodeSlash: Bool) -> String {
        let unreserved = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~"
        var allowed = CharacterSet(charactersIn: unreserved)
        if !encodeSlash { allowed.insert(charactersIn: "/") }
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    static func xmlValue(_ tag: String, in xml: String) -> String? {
        guard let open = xml.range(of: "<\(tag)>"),
              let close = xml.range(of: "</\(tag)>"),
              open.upperBound <= close.lowerBound else { return nil }
        return String(xml[open.upperBound..<close.lowerBound])
    }
}

private extension Digest {
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}

private extension Data {
    var hex: String { map { String(format: "%02x", $0) }.joined() }
}
