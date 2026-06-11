import Foundation
import Combine

@MainActor
class AppViewModel: ObservableObject {
    @Published var servers: [WebDAVServer] = []
    @Published var currentFiles: [WebDAVFile] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var currentPath: [String] = []
    @Published var selectedServer: WebDAVServer?
    @Published var nowPlaying: WebDAVFile?
    @Published var nowPlayingURL: URL?

    private let serversKey = "saved_servers"

    init() {
        loadServers()
    }

    // MARK: - Persistence
    func loadServers() {
        guard let data = UserDefaults.standard.data(forKey: serversKey),
              let decoded = try? JSONDecoder().decode([WebDAVServer].self, from: data) else { return }
        servers = decoded
    }

    func saveServers() {
        if let data = try? JSONEncoder().encode(servers) {
            UserDefaults.standard.set(data, forKey: serversKey)
        }
    }

    func addServer(_ server: WebDAVServer) {
        servers.append(server)
        saveServers()
    }

    func deleteServer(at offsets: IndexSet) {
        servers.remove(atOffsets: offsets)
        saveServers()
    }

    // MARK: - Connect & Browse
    func connect(to server: WebDAVServer) async {
        isLoading = true
        errorMessage = nil
        let client = WebDAVClient(server: server)
        do {
            try await client.testConnection()
            if let idx = servers.firstIndex(where: { $0.id == server.id }) {
                servers[idx].isConnected = true
                saveServers()
            }
            selectedServer = server
            currentPath = []
            await browse(server: server, path: "")
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func browse(server: WebDAVServer, path: String) async {
        isLoading = true
        errorMessage = nil
        let client = WebDAVClient(server: server)
        do {
            let files = try await client.listFiles(at: path)
            currentFiles = files.sorted { a, b in
                if a.isDirectory != b.isDirectory { return a.isDirectory }
                return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func openFolder(_ folder: WebDAVFile, server: WebDAVServer) async {
        currentPath.append(folder.name)
        await browse(server: server, path: folder.path)
    }

    func goBack(server: WebDAVServer) async {
        guard !currentPath.isEmpty else { return }
        currentPath.removeLast()
        let path = currentPath.isEmpty ? "" : "/" + currentPath.joined(separator: "/")
        await browse(server: server, path: path)
    }

    // MARK: - Playback
    func play(file: WebDAVFile, server: WebDAVServer) {
        let client = WebDAVClient(server: server)
        guard let url = client.streamURL(for: file) else { return }
        nowPlaying = file
        nowPlayingURL = url
    }
}
