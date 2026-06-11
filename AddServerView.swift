import SwiftUI

struct AddServerView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var vm: AppViewModel

    @State private var name      = ""
    @State private var host      = ""
    @State private var port      = "5005"
    @State private var path      = "/dav"
    @State private var username  = ""
    @State private var password  = ""
    @State private var useHTTPS  = false
    @State private var isTesting = false
    @State private var statusMsg = ""
    @State private var statusOK  = false

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("البروتوكول")) {
                    Toggle("استخدم HTTPS (موصى به)", isOn: $useHTTPS)
                }
                Section(header: Text("الاتصال")) {
                    HStack {
                        Text("العنوان")
                        Spacer()
                        TextField("192.168.1.100", text: $host)
                            .multilineTextAlignment(.trailing)
                            .autocapitalization(.none)
                            .keyboardType(.URL)
                    }
                    HStack {
                        Text("المنفذ")
                        Spacer()
                        TextField("5005", text: $port)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.numberPad)
                    }
                    HStack {
                        Text("المسار")
                        Spacer()
                        TextField("/dav", text: $path)
                            .multilineTextAlignment(.trailing)
                            .autocapitalization(.none)
                    }
                }
                Section(header: Text("بيانات الدخول")) {
                    HStack {
                        Text("اسم المستخدم")
                        Spacer()
                        TextField("admin", text: $username)
                            .multilineTextAlignment(.trailing)
                            .autocapitalization(.none)
                    }
                    HStack {
                        Text("كلمة السر")
                        Spacer()
                        SecureField("••••••••", text: $password)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Section(header: Text("الاسم")) {
                    TextField("NAS المنزل", text: $name)
                }
                Section {
                    Button(action: testConnection) {
                        HStack {
                            if isTesting {
                                ProgressView().scaleEffect(0.8)
                            }
                            Text(isTesting ? "جاري الاتصال..." : "اختبار الاتصال")
                        }
                    }
                    .disabled(host.isEmpty || isTesting)

                    if !statusMsg.isEmpty {
                        HStack {
                            Image(systemName: statusOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(statusOK ? .green : .red)
                            Text(statusMsg)
                                .font(.footnote)
                                .foregroundColor(statusOK ? .green : .red)
                        }
                    }
                }
            }
            .navigationTitle("سيرفر جديد")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") { save() }
                        .disabled(host.isEmpty)
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func testConnection() {
        isTesting = true
        statusMsg = ""
        let server = buildServer()
        let client = WebDAVClient(server: server)
        Task {
            do {
                try await client.testConnection()
                await MainActor.run {
                    statusMsg = "تم الاتصال بنجاح ✓"
                    statusOK  = true
                    isTesting = false
                }
            } catch {
                await MainActor.run {
                    statusMsg = error.localizedDescription
                    statusOK  = false
                    isTesting = false
                }
            }
        }
    }

    private func save() {
        var server = buildServer()
        server.isConnected = statusOK
        vm.addServer(server)
        dismiss()
    }

    private func buildServer() -> WebDAVServer {
        WebDAVServer(
            name:      name.isEmpty ? host : name,
            host:      host,
            port:      Int(port) ?? 5005,
            path:      path.isEmpty ? "/" : path,
            username:  username,
            password:  password,
            useHTTPS:  useHTTPS
        )
    }
}
