import Foundation

class WebDAVClient: NSObject, XMLParserDelegate {
    private var server: WebDAVServer

    init(server: WebDAVServer) {
        self.server = server
    }

    // MARK: - List files via PROPFIND
    func listFiles(at path: String) async throws -> [WebDAVFile] {
        guard let baseURL = server.baseURL else {
            throw WebDAVError.invalidURL
        }
        let url = baseURL.appendingPathComponent(path)
        var request = URLRequest(url: url)
        request.httpMethod = "PROPFIND"
        request.setValue("1", forHTTPHeaderField: "Depth")
        request.setValue("application/xml", forHTTPHeaderField: "Content-Type")
        request.setValue(basicAuthHeader(), forHTTPHeaderField: "Authorization")
        request.httpBody = propfindBody()

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: config, delegate: SSLDelegate(), delegateQueue: nil)
        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) || httpResponse.statusCode == 207 else {
            throw WebDAVError.serverError
        }
        return parseWebDAVResponse(data: data, basePath: path)
    }

    // MARK: - Build streaming URL
    func streamURL(for file: WebDAVFile) -> URL? {
        guard let baseURL = server.baseURL else { return nil }
        let scheme = server.useHTTPS ? "https" : "http"
        let creds = "\(server.username):\(server.password)"
        let encoded = creds.addingPercentEncoding(withAllowedCharacters: .urlUserAllowed) ?? creds
        var components = URLComponents(url: baseURL.appendingPathComponent(file.path), resolvingAgainstBaseURL: false)
        components?.scheme = scheme
        components?.user = server.username
        components?.password = server.password
        return components?.url ?? URL(string: "\(scheme)://\(encoded)@\(server.host):\(server.port)\(file.path)")
    }

    // MARK: - Test connection
    func testConnection() async throws {
        _ = try await listFiles(at: "")
    }

    // MARK: - Helpers
    private func basicAuthHeader() -> String {
        let creds = "\(server.username):\(server.password)"
        let data = creds.data(using: .utf8)!
        return "Basic \(data.base64EncodedString())"
    }

    private func propfindBody() -> Data {
        let xml = """
        <?xml version="1.0" encoding="utf-8"?>
        <D:propfind xmlns:D="DAV:">
          <D:prop>
            <D:displayname/>
            <D:getcontentlength/>
            <D:getcontenttype/>
            <D:getlastmodified/>
            <D:resourcetype/>
          </D:prop>
        </D:propfind>
        """
        return xml.data(using: .utf8)!
    }

    // MARK: - XML Parsing
    private func parseWebDAVResponse(data: Data, basePath: String) -> [WebDAVFile] {
        let parser = WebDAVXMLParser()
        return parser.parse(data: data)
    }
}

// MARK: - XML Parser
class WebDAVXMLParser: NSObject, XMLParserDelegate {
    private var files: [WebDAVFile] = []
    private var currentElement = ""
    private var currentHref = ""
    private var currentName = ""
    private var currentSize: Int64?
    private var currentType = ""
    private var currentIsDir = false
    private var isFirstEntry = true

    func parse(data: Data) -> [WebDAVFile] {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return files
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        currentElement = elementName
        if elementName == "D:response" || elementName == "response" {
            currentHref = ""
            currentName = ""
            currentSize = nil
            currentType = ""
            currentIsDir = false
        }
        if elementName == "D:collection" || elementName == "collection" {
            currentIsDir = true
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        switch currentElement {
        case "D:href", "href":
            currentHref += trimmed
        case "D:displayname", "displayname":
            currentName += trimmed
        case "D:getcontentlength", "getcontentlength":
            currentSize = Int64(trimmed)
        case "D:getcontenttype", "getcontenttype":
            currentType += trimmed
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName: String?) {
        if elementName == "D:response" || elementName == "response" {
            if isFirstEntry { isFirstEntry = false; return }
            let decodedHref = currentHref.removingPercentEncoding ?? currentHref
            let name = currentName.isEmpty ? (decodedHref as NSString).lastPathComponent : currentName
            if name.isEmpty { return }
            let file = WebDAVFile(
                name: name,
                path: decodedHref,
                isDirectory: currentIsDir,
                size: currentIsDir ? nil : currentSize,
                contentType: currentType.isEmpty ? nil : currentType
            )
            files.append(file)
        }
    }
}

// MARK: - SSL delegate (allows self-signed certs for local NAS)
class SSLDelegate: NSObject, URLSessionDelegate {
    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let serverTrust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

// MARK: - Errors
enum WebDAVError: LocalizedError {
    case invalidURL, serverError, parseError, notFound

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "عنوان السيرفر غير صحيح"
        case .serverError: return "خطأ في الاتصال بالسيرفر"
        case .parseError:  return "خطأ في قراءة البيانات"
        case .notFound:    return "الملف غير موجود"
        }
    }
}
