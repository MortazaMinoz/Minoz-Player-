import SwiftUI

struct ContentView: View {
    @StateObject private var vm = AppViewModel()
    @State private var showAddServer = false

    var body: some View {
        NavigationView {
            List {
                if vm.servers.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "server.rack")
                            .font(.system(size: 48))
                            .foregroundColor(.gray)
                        Text("لا يوجد سيرفرات")
                            .font(.headline)
                            .foregroundColor(.gray)
                        Text("اضغط + لإضافة سيرفر WebDAV")
                            .font(.footnote)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                    .listRowBackground(Color.clear)
                } else {
                    Section(header: Text("سيرفرات WebDAV")) {
                        ForEach(vm.servers) { server in
                            NavigationLink(destination:
                                FileBrowserView(server: server, vm: vm)
                            ) {
                                ServerRow(server: server, vm: vm)
                            }
                        }
                        .onDelete(perform: vm.deleteServer)
                    }
                }

                if let nowPlaying = vm.nowPlaying, let url = vm.nowPlayingURL {
                    Section(header: Text("يُشغَّل الآن")) {
                        NavigationLink(destination:
                            VideoPlayerView(url: url, title: nowPlaying.name)
                        ) {
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color(red: 0.04, green: 0.18, blue: 0.08))
                                        .frame(width: 36, height: 36)
                                    Image(systemName: "play.fill")
                                        .foregroundColor(.green)
                                        .font(.system(size: 14))
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(nowPlaying.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .lineLimit(1)
                                    Text("متابعة التشغيل")
                                        .font(.system(size: 11))
                                        .foregroundColor(.green)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("مشغّل الفيديو")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showAddServer = true }) {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showAddServer) {
                AddServerView(vm: vm)
            }
            .overlay {
                if vm.isLoading {
                    ProgressView("جاري الاتصال...")
                        .padding(20)
                        .background(.ultraThinMaterial)
                        .cornerRadius(12)
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.dark)
    }
}

struct ServerRow: View {
    let server: WebDAVServer
    @ObservedObject var vm: AppViewModel

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(server.isConnected
                        ? Color(red: 0.04, green: 0.2, blue: 0.08)
                        : Color(red: 0.2, green: 0.1, blue: 0.02))
                    .frame(width: 36, height: 36)
                Image(systemName: "server.rack")
                    .foregroundColor(server.isConnected ? .green : .orange)
                    .font(.system(size: 16))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(server.name)
                    .font(.system(size: 14, weight: .medium))
                Text("\(server.useHTTPS ? "https" : "http")://\(server.host):\(server.port)")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }
            Spacer()
            Text(server.isConnected ? "متصل" : "غير متصل")
                .font(.system(size: 11))
                .foregroundColor(server.isConnected ? .green : .orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(server.isConnected
                            ? Color(red: 0.04, green: 0.2, blue: 0.08)
                            : Color(red: 0.2, green: 0.1, blue: 0.02))
                )
        }
        .padding(.vertical, 4)
    }
}
