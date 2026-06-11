import Foundation

struct WebDAVServer: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var host: String
    var port: Int
    var path: String
    var username: String
    var password: String
    var useHTTPS: Bool
    var isConnected: Bool = false

    var baseURL: URL? {
        let scheme = useHTTPS ? "https" : "http"
        let urlString = "\(scheme)://\(host):\(port)\(path)"
        return URL(string: urlString)
    }
}

struct WebDAVFile: Identifiable {
    var id: UUID = UUID()
    var name: String
    var path: String
    var isDirectory: Bool
    var size: Int64?
    var contentType: String?
    var lastModified: Date?

    var isVideo: Bool {
        let videoExtensions = ["mp4","mkv","avi","mov","m4v","wmv","flv","webm","ts","m2ts"]
        let ext = (name as NSString).pathExtension.lowercased()
        return videoExtensions.contains(ext)
    }

    var sizeFormatted: String {
        guard let size = size else { return "" }
        let gb = Double(size) / 1_073_741_824
        let mb = Double(size) / 1_048_576
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        return String(format: "%.0f MB", mb)
    }

    var fileExtension: String {
        (name as NSString).pathExtension.uppercased()
    }
}
