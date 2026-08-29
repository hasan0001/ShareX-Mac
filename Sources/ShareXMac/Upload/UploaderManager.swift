import Foundation

final class UploaderManager {

    static let shared = UploaderManager()

    private(set) var uploaders: [any ImageUploader] = []

    var activeUploader: (any ImageUploader)? {
        uploaders.first { $0.name == AppSettings.shared.activeUploaderName }
    }

    var uploaderNames: [String] { uploaders.map(\.name) }

    private init() {
        uploaders = [
            ImgurUploader(),
            DropboxUploader(),
            S3Uploader(),
            FTPUploader(),
            CustomUploader(),
            GitHubGistUploader(),
            PastebinUploader(),
            HasteUploader(),
            DiscordUploader(),
            AzureStorageUploader(),
            ClipboardOnlyUploader(),
            LocalFileUploader(),
        ]
    }
}
