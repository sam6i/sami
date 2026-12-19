import SwiftUI
import AVKit

struct VideoItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var urlString: String
    var isFavorite = false
    var addedAt = Date()

    var url: URL? { URL(string: urlString) }
}

final class VideoStore: ObservableObject {
    @Published var items: [VideoItem] = [] {
        didSet { save() }
    }

    private let key = "samiVideoLibrary"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([VideoItem].self, from: data) {
            items = decoded
        } else {
            items = [VideoItem(
                title: "مقطع اختبار",
                urlString: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_hevc/master.m3u8"
            )]
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func add(title: String, urlString: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespaces)
        items.insert(VideoItem(
            title: cleanTitle.isEmpty ? "بدون عنوان" : cleanTitle,
            urlString: urlString.trimmingCharacters(in: .whitespaces)
        ), at: 0)
    }

    func toggleFavorite(_ item: VideoItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].isFavorite.toggle()
    }

    func delete(at offsets: IndexSet, from visibleItems: [VideoItem]) {
        let ids = offsets.map { visibleItems[$0].id }
        items.removeAll { ids.contains($0.id) }
    }
}

struct ContentView: View {
    @StateObject private var store = VideoStore()
    @State private var searchText = ""
    @State private var favoritesOnly = false
    @State private var showingAdd = false
    @State private var selectedItem: VideoItem?

    private var visibleItems: [VideoItem] {
        store.items.filter { item in
            (!favoritesOnly || item.isFavorite) &&
            (searchText.isEmpty || item.title.localizedCaseInsensitiveContains(searchText))
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if visibleItems.isEmpty {
                    ContentUnavailableView(
                        "مكتبتك فاضية",
                        systemImage: "play.rectangle",
                        description: Text("اضغط + وأضف رابط فيديو مباشر تملك حق مشاهدته، مثل MP4 أو HLS.")
                    )
                } else {
                    List {
                        ForEach(visibleItems) { item in
                            HStack(spacing: 12) {
                                Button {
                                    selectedItem = item
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "play.circle.fill")
                                            .font(.title2)
                                            .foregroundStyle(.red)
                                        VStack(alignment: .leading) {
                                            Text(item.title)
                                                .foregroundStyle(.primary)
                                                .lineLimit(2)
                                            Text(item.urlString)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                Spacer()
                                Button {
                                    store.toggleFavorite(item)
                                } label: {
                                    Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                                        .foregroundStyle(item.isFavorite ? .red : .secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .onDelete { offsets in
                            store.delete(at: offsets, from: visibleItems)
                        }
                    }
                    .searchable(text: $searchText, prompt: "ابحث في مكتبتك")
                }
            }
            .navigationTitle("Sami Video")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        favoritesOnly.toggle()
                    } label: {
                        Label("المفضلة", systemImage: favoritesOnly ? "heart.fill" : "heart")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Label("إضافة فيديو", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddVideoView { title, urlString in
                    store.add(title: title, urlString: urlString)
                }
            }
            .sheet(item: $selectedItem) { item in
                PlayerView(item: item)
            }
        }
    }
}

struct AddVideoView: View {
    var onAdd: (String, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var urlString = ""
    @State private var showError = false

    var body: some View {
        NavigationStack {
            Form {
                Section("المقطع") {
                    TextField("العنوان", text: $title)
                    TextField("https://example.com/video.mp4", text: $urlString)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section {
                    Text("حط روابط فيديو مباشرة تملك حق مشاهدتها. التطبيق مشغّل شخصي، مو بديل عن يوتيوب ولا يتجاوز إعلانات أي خدمة.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("إضافة فيديو")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("إضافة") {
                        let clean = urlString.trimmingCharacters(in: .whitespaces)
                        if let url = URL(string: clean),
                           ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                            onAdd(title, clean)
                            dismiss()
                        } else {
                            showError = true
                        }
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
            }
            .alert("الرابط غير صحيح", isPresented: $showError) {
                Button("حسناً", role: .cancel) {}
            } message: {
                Text("تأكد أن الرابط يبدأ بـ http أو https وأنه رابط فيديو مباشر.")
            }
        }
    }
}

struct PlayerView: View {
    let item: VideoItem
    @State private var player: AVPlayer?

    var body: some View {
        VStack {
            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea(edges: .bottom)
            } else {
                ContentUnavailableView(
                    "تعذّر تشغيل المقطع",
                    systemImage: "exclamationmark.triangle",
                    description: Text("تأكد أن الرابط مباشر ويعمل.")
                )
            }
            Text(item.title)
                .font(.headline)
                .padding()
        }
        .onAppear {
            if let url = item.url {
                let newPlayer = AVPlayer(url: url)
                player = newPlayer
                newPlayer.play()
            }
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}
