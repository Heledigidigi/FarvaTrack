import SwiftUI

// MARK: - Kişi profili (sohbet başlığına dokununca)

/// WhatsApp'taki kişi bilgisi gibi: büyük avatar, ad, Sesli ara / Ara düğmeleri,
/// medya ve bağlantılar, sohbet baloncuğu (görünüm).
///
/// Liste değil kaydırma: başlık ekranın tam genişliğinde (piksel çimen şeridi kenardan kenara).
/// Varsayılan temada klasik dil: kartsız satırlar, fırça ayırıcılar, halkalı avatar, aralarında kesik çizgi olan düğmeler.
/// Temalıda `ProfilTemasi` (önizleme https://claude.ai/artifact/G3c5Fj37ZTmrkn2aQ6AoCW).
struct ChatContactProfileView: View {
    let viewModel: ChatViewModel
    @Binding var showBubbles: Bool
    /// Medya/bağlantıdan "Sohbette göster": profil (ve üstündekiler) kapanır, konuşma oraya kayar.
    let onJump: (String) -> Void
    /// "Ara": profil kapanır, konuşmada alttaki arama çubuğu açılır (Ctrl+F gibi).
    let onFind: () -> Void

    @Environment(BubbleStyleStore.self) private var bubbleStore
    @State private var media: [ChatMessageItem] = []
    @State private var links: [ChatSharedLink] = []
    @State private var viewerItem: ChatMessageItem?
    @State private var temaSaati = Date.now

    private var isPartner: Bool { viewModel.kind == .partner }
    /// Sohbetin teması; varsayılan temada nil (klasik). Bkz. `ProfilTemasi`.
    private var tema: ProfilTemasi? { ProfilTemasi.secim(viewModel.theme, date: temaSaati) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(alignment: .leading, spacing: tema == nil ? 0 : 12) {
                    medyaBolumu
                    gorunumBolumu
                }
                .padding(.horizontal, Constants.Layout.screenPadding)
                .padding(.bottom, 40)
            }
        }
        .scrollIndicators(.hidden)
        .profilZemini(tema)
        .navigationTitle(isPartner ? "Kişi bilgisi" : "Notlarım")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .fullScreenCover(item: $viewerItem) { item in
            ChatMediaViewer(item: item, viewModel: viewModel)
        }
        .onAppear {
            temaSaati = .now
            reload()
        }
        .onChange(of: viewModel.messages.count) { _, _ in reload() }
    }

    // MARK: Bölümler

    private var medyaBolumu: some View {
        blok {
            NavigationLink {
                ChatSharedContentView(viewModel: viewModel, initialTab: .media, tema: tema, onJump: onJump)
            } label: {
                satir("Medya ve bağlantılar", simge: "photo.on.rectangle", deger: "\(media.count + links.count)")
            }
            .buttonStyle(.plain)
            if !media.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(media.prefix(12)) { item in
                            ChatSharedMediaCell(item: item, viewModel: viewModel)
                                .frame(width: 82, height: 82)
                                .clipShape(RoundedRectangle(cornerRadius: tema?.piksel == true ? 2 : 10, style: .continuous))
                                .onTapGesture { viewerItem = item }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .padding(.bottom, 8)
            }
        }
    }

    private var gorunumBolumu: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Görünüm")
                .font(.system(size: tema == nil ? 17 : 13, weight: .semibold))
                .foregroundStyle(tema == nil ? Color.ftText : tema.ikincilRengi)
                .textCase(tema == nil ? nil : .uppercase)
                .padding(.top, tema == nil ? 24 : 12)
                .padding(.bottom, tema == nil ? 4 : 6)
                .padding(.leading, tema == nil ? 0 : 4)
                .accessibilityAddTraits(.isHeader)
            blok {
                Button {
                    showBubbles = true
                } label: {
                    satir("Sohbet baloncuğu", simge: "paintpalette", deger: bubbleStore.selectedStyle?.name ?? "Varsayılan")
                }
                .buttonStyle(.plain)
                .accessibilityHint("Mesaj baloncuğunun görünümünü değiştir ya da kendi baloncuğunu tasarla")

                ProfilAyirici(tema: tema, tohum: 3)

                NavigationLink {
                    ChatThemePickerView(viewModel: viewModel)
                } label: {
                    satir("Sohbet teması", simge: "photo.artframe", deger: viewModel.theme?.id.title ?? ChatThemeID.plain.title)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Bu sohbetin duvar kâğıdını, çubuklarını ve varsayılan baloncuğunu değiştirir; iki tarafta da görünür")
            }
        }
    }

    /// Varsayılanda kartsız (üstte fırça çizgisi), temalıda temanın bloğu.
    @ViewBuilder
    private func blok<Icerik: View>(@ViewBuilder _ icerik: () -> Icerik) -> some View {
        if let tema {
            VStack(alignment: .leading, spacing: 0) { icerik() }
                .padding(.horizontal, 14)
                .profilBlogu(tema)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                FircaAyirici(tohum: 2)
                icerik()
            }
        }
    }

    private func satir(_ baslik: String, simge: String, deger: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: simge)
                .font(.system(size: 17))
                .foregroundStyle(tema == nil ? KlasikRenk.vurgu : tema.ikonRengi)
                .frame(width: 24)
            Text(baslik).foregroundStyle(tema.metinRengi)
            Spacer(minLength: 12)
            Text(deger).foregroundStyle(tema.ikincilRengi).lineLimit(1)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tema.ikincilRengi.opacity(0.75))
                .accessibilityHidden(true)
        }
        .font(.system(size: 16))
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }

    // MARK: Başlık

    private var header: some View {
        VStack(spacing: 12) {
            avatar
            Text(viewModel.partnerName)
                .font(.title2.bold())
                .foregroundStyle(tema.metinRengi)
                .multilineTextAlignment(.center)
            if isPartner, let presence = viewModel.partnerPresence.text(now: viewModel.now) {
                Text(presence)
                    .font(.subheadline)
                    .foregroundStyle(viewModel.partnerPresence.isOnline ? Color.ftOnline : tema.ikincilRengi)
            } else {
                Text(isPartner ? "Özel sohbet" : "Yalnızca sen görürsün")
                    .font(.subheadline)
                    .foregroundStyle(tema.ikincilRengi)
            }

            HStack(spacing: tema == nil ? 0 : 12) {
                if isPartner {
                    actionButton("Sesli ara", systemImage: "phone.fill") {
                        CallLauncher.call(viewModel)
                    }
                    .disabled(CallManager.shared.phase.isActive)
                    if tema == nil { KesikDikeyCizgi().frame(height: 44) }
                }
                actionButton("Ara", systemImage: "magnifyingglass") {
                    onFind()
                }
                .accessibilityLabel("Mesajlarda ara")
                .accessibilityHint("Sohbete döner ve altta arama çubuğunu açar")
            }
            .padding(.top, 6)

            if case .cayir(let gece) = tema {
                PikselCimenSeridi(gece: gece)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, tema?.ustBosluk ?? 20)
        .padding(.bottom, tema?.piksel == true ? 12 : 20)
        // Temanın küçük izleri: yay ve güneş avatarın arkasında, çiçekler ve kelebekler önünde.
        .background(alignment: .top) { susler(on: false) }
        .overlay(alignment: .top) { susler(on: true) }
        // Genişlik çift sayıya yuvarlanır, sola yaslanır: ortalanan avatar, çiçekler ve çerçeveler yarım noktaya
        // düşmez (ör. 393 pt'lik ekranda 140,5 pt). Yarım noktada piksel çizimler bulanıklaşıyordu.
        .containerRelativeFrame(.horizontal, alignment: .leading) { genislik, _ in (genislik / 2).rounded(.down) * 2 }
    }

    @ViewBuilder
    private var avatar: some View {
        if let tema, isPartner || viewModel.partnerPhotoURL != nil {
            ProfilTemaAvatari(tema: tema, name: viewModel.partnerName, photoURL: viewModel.partnerPhotoURL,
                              presence: viewModel.partnerPresence)
        } else if isPartner || viewModel.partnerPhotoURL != nil {
            HalkaliAvatar(name: viewModel.partnerName, photoURL: viewModel.partnerPhotoURL, boy: 108,
                          cevrimici: viewModel.partnerPresence.isOnline)
        } else {
            HalkaliAvatar(name: viewModel.partnerName, photoURL: nil, boy: 108, simge: "note.text")
        }
    }

    @ViewBuilder
    private func susler(on: Bool) -> some View {
        if let tema {
            ProfilTemaSusleri(tema: tema, on: on)
                .offset(y: tema.ustBosluk + ProfilTemasi.avatarBoyu / 2 - ProfilTemasi.susAvatarMerkezi.y)
        }
    }

    private func actionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.title3)
                Text(title)
                    .font(.footnote.weight(.semibold))
            }
            .foregroundStyle(tema == nil ? KlasikRenk.vurgu : tema.ikonRengi)
            .frame(width: 96, height: 68)
            .background {
                if let tema {
                    Color.clear.profilBlogu(tema)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func reload() {
        media = viewModel.sharedMedia()
        links = viewModel.sharedLinks()
    }
}

/// Klasik düğmelerin arasındaki ince kesik çizgi.
private struct KesikDikeyCizgi: View {
    var body: some View {
        Path { p in
            p.move(to: CGPoint(x: 0.5, y: 0)); p.addLine(to: CGPoint(x: 0.5, y: 44))
        }
        .stroke(KlasikRenk.soluk.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        .frame(width: 1)
        .accessibilityHidden(true)
    }
}

// MARK: - Medya ve bağlantılar

struct ChatSharedContentView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case media = "Medya"
        case links = "Bağlantılar"
        var id: Self { self }
    }

    let viewModel: ChatViewModel
    let initialTab: Tab
    /// Sohbetin teması (kişi ekranından gelir); varsayılanda nil.
    var tema: ProfilTemasi? = nil
    let onJump: (String) -> Void

    @State private var tab: Tab = .media
    @State private var media: [ChatMessageItem] = []
    @State private var links: [ChatSharedLink] = []
    @State private var viewerItem: ChatMessageItem?
    @Environment(\.openURL) private var openURL

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    var body: some View {
        VStack(spacing: 0) {
            Picker("Tür", selection: $tab) {
                ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            switch tab {
            case .media: mediaGrid
            case .links: linkList
            }
        }
        .profilZemini(tema)
        .navigationTitle("Medya ve bağlantılar")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .fullScreenCover(item: $viewerItem) { item in
            ChatMediaViewer(item: item, viewModel: viewModel)
        }
        .onAppear {
            tab = initialTab
            media = viewModel.sharedMedia()
            links = viewModel.sharedLinks()
        }
    }

    @ViewBuilder
    private var mediaGrid: some View {
        if media.isEmpty {
            ContentUnavailableView("Medya yok", systemImage: "photo", description: Text("Sohbette paylaşılan fotoğraf ve videolar burada görünür."))
                .foregroundStyle(tema.ikincilRengi)
        } else {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(media) { item in
                        ChatSharedMediaCell(item: item, viewModel: viewModel)
                            .onTapGesture { viewerItem = item }
                            .contextMenu {
                                Button { onJump(item.id) } label: { Label("Sohbette göster", systemImage: "text.bubble") }
                            }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var linkList: some View {
        if links.isEmpty {
            ContentUnavailableView("Bağlantı yok", systemImage: "link", description: Text("Mesajlarda paylaşılan bağlantılar burada görünür."))
                .foregroundStyle(tema.ikincilRengi)
        } else {
            List(links) { link in
                Button {
                    openURL(link.url)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "link")
                            .foregroundStyle(tema.ikonRengi)
                            .frame(width: 40, height: 40)
                            .background(tema == nil ? Color.ftCardElevated : tema.ikonRengi.opacity(0.14),
                                        in: RoundedRectangle(cornerRadius: tema?.kose ?? 10, style: .continuous))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(link.url.host() ?? link.url.absoluteString)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(tema.metinRengi)
                                .lineLimit(1)
                            Text(link.url.absoluteString)
                                .font(.caption)
                                .foregroundStyle(tema.ikonRengi)
                                .lineLimit(1)
                            Text("\(link.isMine ? "Sen" : viewModel.partnerName) · \(link.date.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption2)
                                .foregroundStyle(tema.ikincilRengi)
                        }
                    }
                }
                .listRowBackground(tema.blokRengi)
                .listRowSeparatorTint(tema == nil ? nil : tema.ikincilRengi.opacity(0.3))
                .contextMenu {
                    Button { onJump(link.messageID) } label: { Label("Sohbette göster", systemImage: "text.bubble") }
                    Button { UIPasteboard.general.url = link.url } label: { Label("Kopyala", systemImage: "doc.on.doc") }
                }
                .accessibilityHint("Bağlantıyı açar. Diğer seçenekler için basılı tut")
            }
            .scrollContentBackground(.hidden)
        }
    }
}

/// Profil/medya ızgarasında tek küçük resim (gerekirse önizlemeyi indirir).
struct ChatSharedMediaCell: View {
    let item: ChatMessageItem
    let viewModel: ChatViewModel
    @State private var url: URL?

    var body: some View {
        // Kare hücre: boyutu ızgaradan alır, fotoğraf ortadan kırpılarak doldurur (taşmaz, üst üste binmez).
        Color.ftCardElevated
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                CachedImageView(url: url ?? item.localThumbnailURL, contentMode: .fill)
            }
            .overlay(alignment: .bottomLeading) {
                if item.message.type == .video {
                    HStack(spacing: 3) {
                        Image(systemName: "video.fill")
                        if let duration = item.message.media?.duration {
                            Text(Duration.seconds(duration).formatted(.time(pattern: .minuteSecond)))
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
                    .padding(5)
                }
            }
            .clipped()
            .contentShape(Rectangle())
        .accessibilityElement()
        .accessibilityLabel(item.message.type == .video ? "Video" : "Fotoğraf")
        .accessibilityAddTraits(.isButton)
        .task(id: item.id) {
            if url == nil, item.localThumbnailURL == nil {
                url = await viewModel.loadThumbnail(for: item)
            }
        }
    }
}

