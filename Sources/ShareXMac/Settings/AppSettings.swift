import Foundation
import SwiftUI

final class AppSettings: ObservableObject {

    static let shared = AppSettings()

    // MARK: - Capture

    @AppStorage("captureCursor")         var captureCursor: Bool = true
    @AppStorage("captureWithDelay")      var captureWithDelay: Bool = false
    @AppStorage("captureDelaySeconds")   var captureDelaySeconds: Double = 2

    // MARK: - After capture

    @AppStorage("openEditorAfterCapture")       var openEditorAfterCapture: Bool = false
    @AppStorage("copyToClipboardAfterCapture")  var copyToClipboardAfterCapture: Bool = false
    @AppStorage("saveToFileAfterCapture")       var saveToFileAfterCapture: Bool = true
    @AppStorage("uploadAfterCapture")           var uploadAfterCapture: Bool = false
    @AppStorage("copyLinkAfterUpload")          var copyLinkAfterUpload: Bool = true

    // MARK: - File saving

    @AppStorage("saveDirectory") var saveDirectory: String = {
        // Match ShareX (Documents\ShareX). Documents is user-visible and writable by a
        // non-sandboxed app without the Pictures-folder TCC prompt.
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("ShareX/Screenshots").path
    }()
    @AppStorage("fileNameFormat") var fileNameFormat: String = "Screenshot %Y-%m-%d at %H.%M.%S"
    @AppStorage("imageFormat")    var imageFormat: String = "PNG"

    // MARK: - Active uploader

    @AppStorage("activeUploaderName") var activeUploaderName: String = "Imgur"

    // MARK: - Imgur

    @AppStorage("imgurClientID") var imgurClientID: String = "546c25a59c58ad7"

    // MARK: - Dropbox

    @AppStorage("dropboxAccessToken") var dropboxAccessToken: String = ""
    @AppStorage("dropboxUploadPath")  var dropboxUploadPath: String = "/ShareX"

    // MARK: - Amazon S3

    @AppStorage("s3Bucket")    var s3Bucket: String = ""
    @AppStorage("s3Region")    var s3Region: String = "us-east-1"
    @AppStorage("s3AccessKey") var s3AccessKey: String = ""
    @AppStorage("s3SecretKey") var s3SecretKey: String = ""
    @AppStorage("s3Endpoint")  var s3Endpoint: String = ""   // empty = AWS default
    @AppStorage("s3CustomDomain") var s3CustomDomain: String = ""  // CDN/custom host for the public URL
    @AppStorage("s3Prefix")    var s3Prefix: String = ""
    @AppStorage("s3ACL")       var s3ACL: String = ""   // empty = don't send ACL (works with modern buckets)

    // MARK: - FTP

    @AppStorage("ftpHost")       var ftpHost: String = ""
    @AppStorage("ftpPort")       var ftpPort: Int = 21
    @AppStorage("ftpUsername")   var ftpUsername: String = ""
    @AppStorage("ftpPassword")   var ftpPassword: String = ""
    @AppStorage("ftpRemotePath") var ftpRemotePath: String = "/"
    @AppStorage("ftpBaseURL")    var ftpBaseURL: String = ""

    // MARK: - Custom

    @AppStorage("customUploadURL")      var customUploadURL: String = ""
    @AppStorage("customFileFormName")   var customFileFormName: String = "file"
    @AppStorage("customResponseURLPath") var customResponseURLPath: String = "url"

    private let customHeadersKey = "customHeaders"
    var customHeaders: [String: String] {
        get { (UserDefaults.standard.dictionary(forKey: customHeadersKey) as? [String: String]) ?? [:] }
        set {
            objectWillChange.send()   // notify SwiftUI so the headers list re-renders
            UserDefaults.standard.set(newValue, forKey: customHeadersKey)
        }
    }

    // MARK: - Hotkeys

    @AppStorage("hotkeyFullScreenData")   private var hotkeyFullScreenData: Data   = defaultHotkey(99)  // F3
    @AppStorage("hotkeyActiveWindowData") private var hotkeyActiveWindowData: Data = defaultHotkey(118) // F4
    @AppStorage("hotkeyRegionData")       private var hotkeyRegionData: Data       = defaultHotkey(96)  // F5

    var hotkeyFullScreen: HotkeyConfig {
        get { decode(hotkeyFullScreenData)   ?? .init(keyCode: 0, modifiers: 0) }
        set { hotkeyFullScreenData   = encode(newValue) }
    }
    var hotkeyActiveWindow: HotkeyConfig {
        get { decode(hotkeyActiveWindowData) ?? .init(keyCode: 0, modifiers: 0) }
        set { hotkeyActiveWindowData = encode(newValue) }
    }
    var hotkeyRegion: HotkeyConfig {
        get { decode(hotkeyRegionData)       ?? .init(keyCode: 0, modifiers: 0) }
        set { hotkeyRegionData       = encode(newValue) }
    }

    // MARK: - Launch at Login

    @AppStorage("launchAtLogin") var launchAtLogin: Bool = false

    // MARK: - GitHub Gist

    @AppStorage("githubToken")    var githubToken: String = ""
    @AppStorage("gistPublic")     var gistPublic: Bool = false

    // MARK: - Pastebin

    @AppStorage("pastebinAPIKey") var pastebinAPIKey: String = ""

    // MARK: - Hastebin

    @AppStorage("hasteServerURL") var hasteServerURL: String = ""

    // MARK: - Discord

    @AppStorage("discordWebhookURL") var discordWebhookURL: String = ""

    // MARK: - Azure Storage

    @AppStorage("azureAccountName")   var azureAccountName: String = ""
    @AppStorage("azureAccountKey")    var azureAccountKey: String = ""
    @AppStorage("azureContainerName") var azureContainerName: String = ""
    @AppStorage("azureCustomDomain")  var azureCustomDomain: String = ""

    // MARK: - After capture extras

    @AppStorage("showInFinderAfterCapture")     var showInFinderAfterCapture: Bool = false
    @AppStorage("copyFilePathAfterCapture")     var copyFilePathAfterCapture: Bool = false
    @AppStorage("shortenURLAfterUpload")        var shortenURLAfterUpload: Bool = false
    @AppStorage("openBrowserAfterUpload")       var openBrowserAfterUpload: Bool = false

    // MARK: - Screen recording

    @AppStorage("recordingShowCursor")          var recordingShowCursor: Bool = true
    @AppStorage("recordingOpenAfterStop")       var recordingOpenAfterStop: Bool = true

    // MARK: - Last capture region (stored as 4 doubles)

    @AppStorage("lastRegionX")      var lastRegionX: Double = 0
    @AppStorage("lastRegionY")      var lastRegionY: Double = 0
    @AppStorage("lastRegionW")      var lastRegionW: Double = 0
    @AppStorage("lastRegionH")      var lastRegionH: Double = 0

    var lastCaptureRegion: CGRect {
        get { CGRect(x: lastRegionX, y: lastRegionY, width: lastRegionW, height: lastRegionH) }
        set { lastRegionX=newValue.minX; lastRegionY=newValue.minY; lastRegionW=newValue.width; lastRegionH=newValue.height }
    }

    // MARK: - Helpers

    private static func defaultHotkey(_ keyCode: Int) -> Data {
        (try? JSONEncoder().encode(HotkeyConfig(keyCode: keyCode, modifiers: 0))) ?? Data()
    }
    private func encode<T: Encodable>(_ v: T) -> Data { (try? JSONEncoder().encode(v)) ?? Data() }
    private func decode<T: Decodable>(_ d: Data) -> T? { try? JSONDecoder().decode(T.self, from: d) }

    private init() {}
}
