import SwiftUI

/// Sohbet sekmesinin kökü: kendime not + arkadaşlarla sohbetler. Sağ üstteki düğmeyle arkadaş eklenir.
/// Bir konuşma açılınca sekme çubuğu gizlenir; geri dönünce yeniden görünür.
struct ChatView: View {
    @Environment(ChatHub.self) private var hub
    @Environment(AuthViewModel.self) private var auth
    @Environment(\.modelContext) private var modelContext
    /// Baloncuk stilleri (8F): hazırlar, kendi tasarımlarım, karşı taraftan indirilenler. Tüm odalarda ortak.
    @State private var bubbleStore = BubbleStyleStore()
    @State private var showBubbles = false
    @State private var showAddFriend = false
    @State private var path: [ChatDestination] = []

    /// Baloncuk seçici kişi ekranından açılır: açık sohbetin temasına bürünür.
    private var acikSohbetTemasi: ProfilTemasi? {
        path.last.flatMap { hub.viewModel(for: $0) }.flatMap { ProfilTemasi.secim($0.theme) }
    }

    var body: some View {
        @Bindable var hub = hub

        NavigationStack(path: $path) {
            ChatRoomListView(
                onOpenPersonal: openPersonal,
                onAddFriend: { showAddFriend = true }
            )
            .navigationTitle("Sohbetler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Hiç arkadaş yokken sağ üstte düğme olmaz; boş ekrandaki kedinin yanındaki düğme yeter.
                if !showsEmptyState {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            Haptics.impact(.light)
                            showAddFriend = true
                        } label: {
                            Image(systemName: "person.badge.plus")
                                .overlay(alignment: .topTrailing) {
                                    if hub.incomingRequestCount > 0 {
                                        Text("\(hub.incomingRequestCount)")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 4)
                                            .frame(minWidth: 16, minHeight: 16)
                                            .background(Color.ftAccent, in: Capsule())
                                            .offset(x: 10, y: -8)
                                    }
                                }
                        }
                        .accessibilityLabel("Arkadaş ekle")
                        .accessibilityValue(hub.incomingRequestCount > 0 ? "\(hub.incomingRequestCount) arkadaşlık isteği" : "")
                    }
                }
            }
            .ftScreenBackground()
            .navigationDestination(for: ChatDestination.self) { destination in
                if let model = hub.viewModel(for: destination) {
                    ChatRoomContent(showBubbles: $showBubbles)
                        .environment(model)
                } else {
                    ProgressView("Sohbet yükleniyor…")
                        .tint(Color.ftAccentLight)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .ftScreenBackground()
                }
            }
            .sheet(isPresented: $showBubbles) {
                BubblePickerView(store: bubbleStore, tema: acikSohbetTemasi)
            }
            .sheet(isPresented: $showAddFriend) {
                AddFriendView(
                    friends: hub.friends,
                    onOpenRoom: { chatID in
                        // Kabul edilen istekten açılan sohbete geçilir.
                        showAddFriend = false
                        path = [.room(chatID)]
                    },
                    onOpenPersonal: {
                        // Aramada kendi satırına dokununca kendinle sohbet kurulur ve Sohbetler listesine gelir.
                        showAddFriend = false
                        guard hub.personal.phase != .ready else { return }
                        Task { if await hub.createPersonalRoom() { Haptics.success() } }
                    }
                )
            }
            .alert("Bir sorun oluştu", isPresented: Binding(get: { hub.errorMessage != nil }, set: { if !$0 { hub.errorMessage = nil } })) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(hub.errorMessage ?? "")
            }
        }
        .environment(bubbleStore)
        .task(id: auth.currentUser?.id) {
            guard let userID = auth.currentUser?.id else { return }
            bubbleStore.configure(context: modelContext, userID: userID)
            await bubbleStore.syncAll()
        }
        .onAppear {
            hub.isTabVisible = true
            updateOpenConversation()
        }
        .onDisappear { hub.isTabVisible = false }
        .onChange(of: path) { updateOpenConversation() }
        // Bildirim ya da uygulama içi şeritten gelen "şu sohbeti aç" isteği.
        .onChange(of: hub.pendingOpen, initial: true) { _, destination in
            guard let destination else { return }
            path = [destination]
            hub.pendingOpen = nil
        }
        .onChange(of: hub.personal.phase) { _, phase in
            if phase != .ready { path.removeAll { $0 == .personal } }
            updateOpenConversation()
        }
        .task {
            // "Yazıyor…" ve düzenleme süresi gibi zamana bağlı bilgileri tazeler.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                hub.tick()
            }
        }
    }

    /// Henüz hiç arkadaş yok (liste yüklendikten sonra): kara kedili boş ekran gösterilir.
    private var showsEmptyState: Bool {
        hub.hasLoadedRooms && hub.friendRooms.isEmpty
    }

    /// Not sohbeti yoksa tek dokunuşla açılır ve hemen geçilir.
    private func openPersonal() {
        if hub.personal.phase == .ready {
            path = [.personal]
            return
        }
        Task {
            if await hub.createPersonalRoom() {
                Haptics.success()
                path = [.personal]
            }
        }
    }

    /// Yalnızca ekrandaki konuşmanın mesajları okundu sayılır.
    private func updateOpenConversation() {
        hub.openConversation = path.last
    }
}

// MARK: - Uygulama içi bildirim şeridi

/// Uygulama açıkken gelen mesaj: üstte birkaç saniye görünür; dokununca sohbet açılır, yukarı kaydırınca kapanır.
struct ChatBannerView: View {
    let banner: ChatBanner
    let onOpen: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: banner.destination == .personal ? "note.text" : "bubble.left.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Color.ftAccent, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(banner.title).font(.subheadline.bold()).lineLimit(1)
                    Text(banner.body).font(.subheadline).foregroundStyle(Color.ftTextSecondary).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Color.ftCardElevated, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .gesture(DragGesture(minimumDistance: 10).onEnded { value in
            if value.translation.height < -10 { onDismiss() }
        })
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Yeni mesaj, \(banner.title): \(banner.body)")
        .accessibilityHint("Sohbeti açar")
        .task(id: banner.id) {
            Haptics.impact(.light)
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { onDismiss() }
        }
    }
}

// MARK: - Oda içeriği

/// Bir odanın ekranı: yükleniyor / oda yok / konuşma.
struct ChatRoomContent: View {
    @Environment(ChatViewModel.self) private var viewModel
    @Binding var showBubbles: Bool
    @State private var showProfile = false
    /// Piksel Çayır'da çubuk renkleri gece/gündüz değişir; dakikada bir yenilenir.
    @State private var themeClock = Date.now
    /// Ekranda güneşin yeri (Tepedeki Kedi: baloncuk rengi güneşe uzaklığa göre).
    @State private var screenFrame: CGRect = .zero
    /// Üst çubuğun alt kenarı (pencere koordinatında): duvar kâğıdının önemli bölgesi bunun altına yerleşir.
    @State private var contentTop: CGFloat = 0

    /// Odanın teması (iki tarafta aynı). Konuşma hazır değilken tema uygulanmaz.
    private var theme: ChatThemeChoice? {
        guard viewModel.phase == .ready, let theme = viewModel.theme, theme.id != .plain else { return nil }
        return theme
    }

    private var look: ChatThemeLook? { ChatThemeLook.look(for: theme, date: themeClock) }

    private var sunInfo: ChatThemeSunInfo? {
        guard theme?.id == .hillCat, screenFrame.width > 0 else { return nil }
        let sun = ChatThemeSun.sunPoint(in: screenFrame.size, visible: wallpaperVisible)
        return ChatThemeSunInfo(sun: CGPoint(x: screenFrame.minX + sun.x, y: screenFrame.minY + sun.y), screen: screenFrame.size)
    }

    /// Duvar kâğıdında çubukların arasında kalan bölge (duvar kâğıdının kendi koordinatında).
    private var wallpaperVisible: CGRect? {
        guard screenFrame.height > 0, contentTop > screenFrame.minY else { return nil }
        return WallpaperFit.chatVisibleRect(screen: screenFrame.size, topInset: contentTop - screenFrame.minY)
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        Group {
            switch viewModel.phase {
            case .idle, .loading:
                ProgressView("Sohbet yükleniyor…")
                    .tint(Color.ftAccentLight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .unpaired:
                // Oda kaldırıldı (ör. karşı taraf hesabını sildi).
                ContentUnavailableView("Sohbet bulunamadı", systemImage: "bubble.left.and.exclamationmark.bubble.right",
                                       description: Text("Bu sohbet artık mevcut değil."))
            case .ready:
                ChatConversationView()
            }
        }
        // Tema: sohbet duvar kâğıdının önünde; ince ayırıcı çizgi üst çubuğun hemen altında.
        .safeAreaInset(edge: .top, spacing: 0) { look?.separatorLine }
        .environment(\.chatThemeLook, look)
        .environment(\.chatTint, look.map(ChatTint.init(look:)) ?? .app)
        .environment(\.chatThemeSun, sunInfo)
        .background {
            if let theme {
                ZStack {
                    ChatThemeWallpaper(choice: theme, visible: wallpaperVisible)
                        .ignoresSafeArea()
                        .background(GeometryReader { proxy in
                            Color.clear
                                .onAppear { screenFrame = proxy.frame(in: .global) }
                                .onChange(of: proxy.frame(in: .global)) { _, frame in screenFrame = frame }
                        }.ignoresSafeArea())
                    // Güvenli alanda kalan çerçevenin üstü = üst çubuğun altı (klavye yalnızca altı değiştirir).
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { contentTop = proxy.frame(in: .global).minY }
                            .onChange(of: proxy.frame(in: .global).minY) { _, top in contentTop = top }
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .modifier(ThemeOrAppBackground(isThemed: theme != nil))
        .task(id: theme?.id) {
            guard theme?.id == .pixelMeadow else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                themeClock = .now
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        // Geri düğmesinde yalnızca ok: "Sohbetler" yazısı gösterilmez (kaydırarak geri dönme korunur).
        .toolbarRole(.editor)
        // Üst çubuk (kişi adı ve geri oku) yazma alanıyla aynı zeminde; temada yarı saydam, duvar kâğıdı arkasından görünür.
        .toolbarBackground(look?.chrome.color ?? Color.ftChrome, for: .navigationBar)
        .toolbarBackground(viewModel.phase == .ready ? .visible : .automatic, for: .navigationBar)
        .toolbarColorScheme(look?.colorScheme, for: .navigationBar)
        .tint(look?.icon.color)
        // Açık konuşmada (ve sticker panelinde) alttaki sekmeler gizlenir; geri dönünce görünür.
        .toolbar(viewModel.phase == .ready ? .hidden : .visible, for: .tabBar)
        .toolbar {
            if viewModel.phase == .ready {
                // Ortadaki başlık boş: kişi solda, geri okunun yanında (WhatsApp gibi). Başlık metni
                // yine de geri düğmesi için `navigationTitle` olarak kalır.
                ToolbarItem(placement: .principal) {
                    Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
                }
                // Başlığa dokununca kişi profili (WhatsApp'taki gibi).
                ToolbarItem(placement: .topBarLeading) {
                    Button { showProfile = true } label: {
                        HStack(spacing: 8) {
                            if viewModel.kind == .partner {
                                PresenceAvatarView(name: viewModel.partnerName, photoURL: viewModel.partnerPhotoURL,
                                                   presence: viewModel.partnerPresence, size: 32)
                            } else if viewModel.partnerPhotoURL != nil {
                                AvatarView(name: viewModel.partnerName, photoURL: viewModel.partnerPhotoURL)
                                    .frame(width: 32, height: 32)
                            } else {
                                Image(systemName: "note.text")
                                    .font(.footnote)
                                    .frame(width: 32, height: 32)
                                    .background(Color.ftCardElevated, in: Circle())
                            }
                            VStack(alignment: .leading, spacing: 0) {
                                Text(viewModel.partnerName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                ChatPresenceSubtitle(viewModel: viewModel)
                            }
                        }
                        .foregroundStyle(look?.chromeText.color ?? Color.ftText)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel([viewModel.partnerName, viewModel.partnerSubtitle].compactMap { $0 }.joined(separator: ", "))
                    .accessibilityHint("Kişi bilgisini, medyayı ve aramayı açar")
                    .accessibilityAddTraits(.isButton)
                }
            }
            if viewModel.phase == .ready, viewModel.kind == .partner {
                ToolbarItem(placement: .primaryAction) {
                    Button { CallLauncher.call(viewModel) } label: { Image(systemName: "phone.fill") }
                        .accessibilityLabel("Sesli ara")
                        .accessibilityHint("\(viewModel.partnerName) adlı kişiyi sesli arar")
                        .disabled(CallManager.shared.phase.isActive)
                }
            }
        }
        .navigationDestination(isPresented: $showProfile) {
            ChatContactProfileView(
                viewModel: viewModel,
                showBubbles: $showBubbles,
                onJump: { messageID in
                    viewModel.pendingJumpMessageID = messageID
                    showProfile = false
                },
                onFind: {
                    // WhatsApp gibi: konuşmaya dönülür, altta arama çubuğu açılır.
                    viewModel.beginFind()
                    showProfile = false
                }
            )
        }
        .alert("Bir sorun oluştu", isPresented: $viewModel.hasError) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var title: String {
        if viewModel.phase == .ready { return viewModel.partnerName }
        return "Sohbet"
    }
}


/// Tema yoksa uygulamanın zemini (Klasik / Koyu).
private struct ThemeOrAppBackground: ViewModifier {
    let isThemed: Bool

    func body(content: Content) -> some View {
        if isThemed { content } else { content.ftScreenBackground() }
    }
}

// MARK: - Sohbet listesi

/// Sohbet listesi (klasik tasarım, 2026-12-02): kart yok, satırlar kâğıt zeminde, aralarında fırça ayırıcı.
/// Avatarlar fırça halkalı; çevrimiçi yalnız yeşil noktayla gösterilir. Kendinle sohbet arkadaş aramasında
/// kendi satırına dokununca kurulur; kurulduktan sonra listenin en üstünde, "Ad (Sen)" adıyla durur. Hiç arkadaş yokken kara kedili boş ekran gelir.
struct ChatRoomListView: View {
    @Environment(ChatHub.self) private var hub
    var onOpenPersonal: () -> Void = {}
    var onAddFriend: () -> Void = {}

    var body: some View {
        let rooms = hub.friendRooms
        let incoming = hub.friends.incoming
        let bos = rooms.isEmpty && hub.hasLoadedRooms
        let notVar = hub.personal.phase == .ready

        Group {
            if bos && incoming.isEmpty {
                // Arkadaş yok: liste yerine düz yerleşim (List satırının içinde kedi ve düğme bozuluyordu).
                // Kendinle sohbet varsa en üstte durur, kedi altında.
                VStack(spacing: 0) {
                    if notVar {
                        Button(action: onOpenPersonal) {
                            ChatRoomRow(viewModel: hub.personal)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Kendinle sohbeti açar")
                        .padding(.horizontal, Constants.Layout.screenPadding)
                        .padding(.top, 8)
                    }
                    Spacer(minLength: 0).frame(maxHeight: notVar ? 140 : 210)
                    NoFriendsView(onAdd: onAddFriend)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    if !incoming.isEmpty {
                        ForEach(incoming) { request in
                            ChatFriendRequestRow(request: request, friends: hub.friends)
                                .klasikListeSatiri()
                        }
                        FircaAyirici(tohum: 2)
                            .klasikListeSatiri(ust: 4, alt: 8)
                    }

                    if notVar {
                        Button(action: onOpenPersonal) {
                            ChatRoomRow(viewModel: hub.personal)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Kendinle sohbeti açar")
                        .klasikListeSatiri(ayirici: !rooms.isEmpty)
                    }

                    if bos {
                        NoFriendsView(onAdd: onAddFriend)
                            .padding(.top, notVar ? 24 : 40)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } else if !rooms.isEmpty {
                        ForEach(Array(rooms.enumerated()), id: \.element.pinnedChatID) { index, model in
                            if let chatID = model.pinnedChatID {
                                NavigationLink(value: ChatDestination.room(chatID)) {
                                    ChatRoomRow(viewModel: model)
                                }
                                .klasikListeSatiri(ayirici: index < rooms.count - 1)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .kenarErimesi()
            }
        }
        .animation(.easeOut(duration: 0.25), value: rooms.map(\.pinnedChatID))
        .animation(.easeOut(duration: 0.25), value: incoming.map(\.id))
    }
}

private extension View {
    /// Kâğıt zeminde kartsız liste satırı; istenirse altında, yazının hizasından başlayan fırça ayırıcı.
    func klasikListeSatiri(ayirici: Bool = false, ust: CGFloat = 6, alt: CGFloat = 6) -> some View {
        self
            .padding(.bottom, ayirici ? 8 : 0)
            .overlay(alignment: .bottomLeading) {
                if ayirici {
                    FircaAyirici(tohum: 5)
                        .padding(.leading, 64)
                }
            }
            .listRowInsets(EdgeInsets(top: ust, leading: Constants.Layout.screenPadding, bottom: alt, trailing: Constants.Layout.screenPadding))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

/// Sohbet listesindeki arkadaşlık isteği: halkalı avatar, ad, reddet (ince halka) ve kabul (mum mühür).
struct ChatFriendRequestRow: View {
    let request: FriendRequest
    let friends: FriendsViewModel

    var body: some View {
        let busy = friends.busy.contains(request.from.userID)
        let ad = request.from.displayName.isEmpty ? "@\(request.from.username)" : request.from.displayName
        HStack(spacing: 12) {
            HalkaliAvatar(name: request.from.displayName, photoURL: request.from.photoURL, boy: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(ad)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(KlasikRenk.murekkep)
                    .lineLimit(1)
                Text("seni eklemek istiyor")
                    .font(.system(size: 14))
                    .foregroundStyle(KlasikRenk.ikincil)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 4)
            KlasikSimgeDugmesi(simge: .reddet, etiket: "\(ad) isteğini reddet") {
                Task { await friends.remove(request) }
            }
            .disabled(busy)
            KlasikSimgeDugmesi(simge: .kabul, etiket: "\(ad) isteğini kabul et", yukleniyor: busy) {
                Task { _ = await friends.accept(request) }
            }
            .padding(.trailing, -6)
        }
        .frame(minHeight: 60)
    }
}

/// Henüz arkadaş yokken: sola yaslı kara kedi (başındaki bekleme simgesi adım adım döner),
/// sağında kısa metin ve ortalanmış "Arkadaş ekle" düğmesi.
struct NoFriendsView: View {
    var onAdd: () -> Void = {}

    var body: some View {
        HStack(alignment: .center, spacing: 38) {
            BekleyenKaraKedi()
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Henüz kimse yok")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(KlasikRenk.murekkep)
                    Text("Burası biraz yalnız kaldı 😿")
                        .font(.system(size: 14))
                        .foregroundStyle(KlasikRenk.ikincil)
                }
                .fixedSize()
                Button {
                    Haptics.impact(.light)
                    onAdd()
                } label: {
                    Label("Arkadaş ekle", systemImage: "person.badge.plus")
                        .labelStyle(.titleAndIcon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(hex: "#8E2A22"))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .overlay(Capsule().strokeBorder(Color(hex: "#8E2A22").opacity(0.7), lineWidth: 1.3))
                }
                .buttonStyle(.plain)
                .fixedSize()
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}

/// Kara kedi + başındaki bekleme simgesi. Simge ayrı görsel; 1,2 saniyede sekiz adımda bir tur döner.
/// Hareket azaltma açıksa durur.
struct BekleyenKaraKedi: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Kedi 120 × 125 pt; simgenin merkezi kedinin içinde (110.9, 29.1) noktasında.
    private let kediBoyu = CGSize(width: 120, height: 125)
    private let simgeBoyu: CGFloat = 31.4
    private let simgeMerkezi = CGPoint(x: 110.9, y: 29.1)
    private static let adimSuresi = 1.2 / 8

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image("KaraKedi")
                .resizable()
                .interpolation(.high)
                .frame(width: kediBoyu.width, height: kediBoyu.height)
            simge
                .frame(width: simgeBoyu, height: simgeBoyu)
                .offset(x: simgeMerkezi.x - simgeBoyu / 2, y: simgeMerkezi.y - simgeBoyu / 2)
        }
        .frame(width: kediBoyu.width, height: kediBoyu.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var simge: some View {
        if reduceMotion {
            Image("KaraKediSimge").resizable().interpolation(.high)
        } else {
            TimelineView(.periodic(from: .now, by: Self.adimSuresi)) { context in
                let adim = Int(context.date.timeIntervalSinceReferenceDate / Self.adimSuresi) % 8
                Image("KaraKediSimge")
                    .resizable()
                    .interpolation(.high)
                    .rotationEffect(.degrees(Double(adim) * 45))
            }
        }
    }
}

/// Sohbet listesindeki satır: halkalı avatar (çevrimiçiyse yeşil nokta), ad, saat, son mesaj, mühürlü okunmamış sayısı.
struct ChatRoomRow: View {
    let viewModel: ChatViewModel

    var body: some View {
        let okunmamis = viewModel.unreadCount > 0
        HStack(spacing: 12) {
            avatar
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(KlasikRenk.murekkep)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    if let date = viewModel.messages.last?.message.createdAt {
                        Text(date, format: Date.FormatStyle(date: .omitted, time: .shortened))
                            .font(.system(size: 12, weight: okunmamis ? .semibold : .regular))
                            .foregroundStyle(okunmamis ? Color(hex: "#8E2A22") : KlasikRenk.ikincil)
                    }
                }
                HStack(spacing: 8) {
                    Text(subtitle)
                        .font(.system(size: 15))
                        .italic(viewModel.isPartnerTyping)
                        .foregroundStyle(viewModel.isPartnerTyping ? KlasikRenk.vurgu
                                         : (okunmamis ? KlasikRenk.murekkep : KlasikRenk.ikincil))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    if okunmamis {
                        MumMuhur(boy: 24) {
                            Text("\(viewModel.unreadCount)")
                                .font(.system(size: 10.5, weight: .bold))
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(okunmamis ? "\(viewModel.unreadCount) okunmamış mesaj" : "")
    }

    @ViewBuilder
    private var avatar: some View {
        if viewModel.kind == .personal {
            HalkaliAvatar(name: viewModel.partnerName, photoURL: viewModel.partnerPhotoURL, boy: 52)
        } else {
            HalkaliAvatar(name: viewModel.partnerName, photoURL: viewModel.partnerPhotoURL, boy: 52,
                          cevrimici: viewModel.phase == .ready && viewModel.partnerPresence.isOnline)
        }
    }

    private var title: String {
        viewModel.partnerName
    }

    private var subtitle: String {
        if viewModel.isPartnerTyping { return "yazıyor…" }
        if let last = viewModel.messages.last {
            let prefix = last.isMine && viewModel.kind == .partner ? "Sen: " : ""
            return prefix + last.displayText
        }
        return "Henüz mesaj yok"
    }
}

// MARK: - Başlık altı: yazıyor / çevrimiçi / son görülme

/// Sohbet başlığında adın altında: yeşil "çevrimiçi", gri "son görülme …", bordo "yazıyor…".
struct ChatPresenceSubtitle: View {
    let viewModel: ChatViewModel

    var body: some View {
        Group {
            if viewModel.isPartnerTyping {
                Text("yazıyor…").foregroundStyle(Color.ftAccentLight)
            } else if let text = viewModel.partnerPresence.text(now: viewModel.now) {
                Text(text).foregroundStyle(viewModel.partnerPresence.isOnline ? Color.ftOnline : Color.ftTextSecondary)
            } else {
                Text(viewModel.kind == .personal ? "sen" : "bilgi için dokun").foregroundStyle(Color.ftTextSecondary)
            }
        }
        .font(.caption2)
        .lineLimit(1)
        .contentTransition(.opacity)
        .animation(.easeInOut(duration: 0.25), value: viewModel.partnerSubtitle)
    }
}

