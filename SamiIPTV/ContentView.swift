import SwiftUI
import AVKit

struct ContentView: View {
    @AppStorage("playlistURL") private var playlistURLString = ""
    @State private var channels: [Channel] = []
    @State private var searchText = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingSettings = false
    @State private var selectedChannel: Channel?

    private var filteredChannels: [Channel] {
        guard !searchText.isEmpty else { return channels }
        return channels.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.group.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("جارٍ تحميل القنوات…")
                } else if channels.isEmpty {
                    ContentUnavailableView(
                        "لا توجد قنوات بعد",
                        systemImage: "tv",
                        description: Text("أضف رابط قائمة M3U الخاصة بك من الإعدادات، أو جرّب قناة الاختبار.")
                    )
                } else {
                    List(filteredChannels) { channel in
                        Button {
                            selectedChannel = channel
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImage(url: channel.logoURL) { image in
                                    image.resizable().scaledToFit()
                                } placeholder: {
                                    Image(systemName: "tv")
                                        .foregroundStyle(.secondary)
                                }
                                .frame(width: 44, height: 44)

                                VStack(alignment: .leading) {
                                    Text(channel.name)
                                        .foregroundStyle(.primary)
                                    Text(channel.group)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .searchable(text: $searchText, prompt: "ابحث عن قناة")
                }
            }
            .navigationTitle("Sami IPTV")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        loadDemoChannel()
                    } label: {
                        Label("قناة اختبار", systemImage: "play.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Label("الإعدادات", systemImage: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView(playlistURLString: $playlistURLString) {
                    Task { await loadPlaylist() }
                }
            }
            .sheet(item: $selectedChannel) { channel in
                PlayerView(channel: channel)
            }
            .alert("حدث خطأ", isPresented: .constant(errorMessage != nil)) {
                Button("حسناً") { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .task {
                if !playlistURLString.isEmpty {
                    await loadPlaylist()
                }
            }
        }
    }

    private func loadDemoChannel() {
        // بث اختبار رسمي من Apple لفحص المشغّل فقط
        if let url = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_hevc/master.m3u8") {
            channels = [Channel(name: "قناة اختبار Apple", group: "اختبار",
                                logoURL: nil, streamURL: url)]
        }
    }

    private func loadPlaylist() async {
        guard let url = URL(string: playlistURLString.trimmingCharacters(in: .whitespaces)) else {
            errorMessage = "رابط القائمة غير صحيح."
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let text = String(data: data, encoding: .utf8) else {
                errorMessage = "تعذّرت قراءة ملف القائمة."
                return
            }
            channels = PlaylistParser.parse(text)
            if channels.isEmpty {
                errorMessage = "لم أجد قنوات في هذه القائمة. تأكد أنها بصيغة M3U."
            }
        } catch {
            errorMessage = "تعذّر تحميل القائمة: \(error.localizedDescription)"
        }
    }
}

struct SettingsView: View {
    @Binding var playlistURLString: String
    var onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("رابط قائمة M3U") {
                    TextField("https://example.com/playlist.m3u", text: $playlistURLString)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section {
                    Text("استخدم فقط قائمة اشتراك تملك حق استخدامها. التطبيق لا يحتوي على أي قنوات جاهزة.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("الإعدادات")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ وتحميل") {
                        dismiss()
                        onSave()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
            }
        }
    }
}

struct PlayerView: View {
    let channel: Channel
    @State private var player: AVPlayer?

    var body: some View {
        VStack {
            VideoPlayer(player: player)
                .ignoresSafeArea(edges: .bottom)
            Text(channel.name)
                .font(.headline)
                .padding()
        }
        .onAppear {
            let newPlayer = AVPlayer(url: channel.streamURL)
            player = newPlayer
            newPlayer.play()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}
