import SwiftUI

/// Arkadaş ekle: önce kendi kullanıcı adını seç, sonra kullanıcı adıyla ara ve istek gönder.
/// Gelen ve gönderilen istekler de burada.
struct AddFriendView: View {
    @Bindable var friends: FriendsViewModel
    /// Bir isteği kabul edince açılan sohbete geçmek için.
    var onOpenRoom: (String) -> Void = { _ in }
    /// Aramada kendi satırına dokununca kendinle sohbeti kurmak için.
    var onOpenPersonal: () -> Void = {}
    @Environment(\.dismiss) private var dismiss
    @State private var editingUsername = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationStack {
            Group {
                switch friends.myUsername {
                case .none:
                    VStack(spacing: 12) {
                        ProgressView().tint(Color.ftAccentLight)
                        Button("Tekrar dene") { Task { await friends.loadUsername() } }
                            .font(.footnote)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .some(let name) where name.isEmpty || editingUsername:
                    UsernameSetupView(friends: friends, isChange: !name.isEmpty) {
                        editingUsername = false
                    }
                default:
                    searchList
                }
            }
            .klasikEkran("Arkadaş ekle")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").foregroundStyle(KlasikRenk.vurgu) }
                        .accessibilityLabel("Kapat")
                }
            }
            .alert("Bir sorun oluştu", isPresented: Binding(get: { friends.errorMessage != nil },
                                                           set: { if !$0 { friends.errorMessage = nil } })) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(friends.errorMessage ?? "")
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: Arama

    /// Arama (klasik tasarım, 2026-12-02): fırça altı çizili arama satırı, kartsız sonuçlar, fırça ayırıcılar.
    private var searchList: some View {
        KlasikAyarKaydirma {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(KlasikRenk.eksen)
                Text("@").foregroundStyle(KlasikRenk.eksen)
                TextField("kullanıcı adı", text: $friends.query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.ftText)
                    .accessibilityLabel("Kullanıcı adıyla ara")
                if friends.isSearching { ProgressView().controlSize(.small) }
            }
            .font(.system(size: 18))
            .frame(minHeight: 48)
            .overlay(alignment: .bottom) {
                FircaCizgiSekli(kalinlik: 1, tohum: 241).fill(KlasikRenk.tik.opacity(0.7)).frame(height: 4)
            }

            if let me = friends.me {
                HStack(spacing: 4) {
                    Text("Senin kullanıcı adın: @\(me.username) ·")
                    Button("Değiştir") {
                        friends.usernameInput = me.username
                        editingUsername = true
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(KlasikRenk.vurgu)
                }
                .font(.system(size: 12.5))
                .foregroundStyle(Color.ftTextSecondary)
                .padding(.top, 10)
            }

            if !friends.query.isEmpty {
                AyarBolumu(metin: "Sonuçlar")
                if friends.results.isEmpty, !friends.isSearching {
                    Text("Bu adla başlayan kimse yok.")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.ftTextSecondary)
                }
                ForEach(Array(friends.results.enumerated()), id: \.element.id) { index, profile in
                    if index > 0 { FircaAyirici(tohum: index).opacity(0.7) }
                    FriendResultRow(profile: profile, friends: friends, onOpenPersonal: onOpenPersonal)
                }
            }

            if !friends.incoming.isEmpty {
                AyarAyiraci(tohum: 31)
                AyarBolumu(metin: "Gelen istekler")
                ForEach(friends.incoming) { request in
                    FriendRequestRow(request: request, friends: friends) {
                        onOpenRoom(ChatID.make(request.from.userID, request.to.userID))
                    }
                }
            }

            if !friends.outgoing.isEmpty {
                AyarAyiraci(tohum: 32)
                AyarBolumu(metin: "Gönderdiğin istekler")
                ForEach(friends.outgoing) { request in
                    HStack(spacing: 12) {
                        FriendIdentity(profile: request.to)
                        Spacer()
                        Button("Geri çek") { Task { await friends.remove(request) } }
                            .font(.system(size: 15))
                            .foregroundStyle(KlasikRenk.eksen)
                            .frame(minHeight: 44)
                            .disabled(friends.busy.contains(request.to.userID))
                    }
                    .frame(minHeight: 64)
                }
            }
        }
        .onAppear { if friends.incoming.isEmpty { searchFocused = true } }
    }
}

// MARK: - Kullanıcı adı seçimi

private struct UsernameSetupView: View {
    @Bindable var friends: FriendsViewModel
    let isChange: Bool
    let onDone: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(isChange ? "Kullanıcı adını değiştir" : "Önce bir kullanıcı adı seç")
                        .font(.title3.bold())
                        .foregroundStyle(Color.ftText)
                    Text("Arkadaşların seni bu adla bulup ekleyecek. Harf, rakam, nokta ve alt çizgi kullanabilirsin.")
                        .font(.subheadline)
                        .foregroundStyle(Color.ftTextSecondary)
                }

                HStack(spacing: 4) {
                    Text("@").font(.title3.weight(.semibold)).foregroundStyle(Color.ftTextSecondary)
                    TextField("kullaniciadi", text: $friends.usernameInput)
                        .font(.title3.weight(.semibold))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(save)
                        .accessibilityLabel("Kullanıcı adı")
                }
                .foregroundStyle(Color.ftText)
                .frame(height: Constants.Layout.fieldHeight)
                .overlay(alignment: .bottom) {
                    FircaCizgiSekli(kalinlik: 1, tohum: 251).fill(KlasikRenk.tik.opacity(0.7)).frame(height: 4)
                }

                let normalized = ChatUsername.normalize(friends.usernameInput)
                if let problem = friends.usernameProblem {
                    Label(problem, systemImage: "exclamationmark.circle")
                        .font(.footnote)
                        .foregroundStyle(Color.ftWarning)
                } else if !normalized.isEmpty, normalized != friends.usernameInput {
                    Text("Şöyle kaydedilecek: @\(normalized)")
                        .font(.footnote)
                        .foregroundStyle(Color.ftTextSecondary)
                }

                Button(action: save) {
                    if friends.isSavingUsername { ProgressView().tint(Color(hex: "#F7EBD3")) } else { Text("Kaydet") }
                }
                    .buttonStyle(.klasikDolgu)
                    .frame(maxWidth: .infinity)
                    .disabled(friends.isSavingUsername || !ChatUsername.isValid(normalized))

                if isChange {
                    Button("Vazgeç", action: onDone)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(KlasikRenk.eksen)
                }
            }
            .padding(Constants.Layout.screenPadding)
        }
        .onAppear { focused = true }
    }

    private func save() {
        Task {
            if await friends.saveUsername() { onDone() }
        }
    }
}

// MARK: - Satırlar

/// Avatar + ad + @kullanıcı adı.
struct FriendIdentity: View {
    let profile: FriendProfile

    var body: some View {
        HStack(spacing: 12) {
            HalkaliAvatar(name: profile.displayName, photoURL: profile.photoURL, boy: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(profile.displayName.isEmpty ? "@\(profile.username)" : profile.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.ftText)
                    .lineLimit(1)
                if !profile.username.isEmpty {
                    Text("@\(profile.username)")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.ftTextSecondary)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FriendResultRow: View {
    let profile: FriendProfile
    let friends: FriendsViewModel
    let onOpenPersonal: () -> Void

    var body: some View {
        if friends.relation(to: profile.userID) == .me {
            // Kendi satırına dokununca arkadaş eklenmez; kendinle sohbet kurulup Sohbetler'e gelir.
            Button {
                Haptics.impact(.light)
                onOpenPersonal()
            } label: {
                HStack(spacing: 12) {
                    FriendIdentity(profile: profile)
                    Spacer()
                    Text("Sen").font(.system(size: 15)).foregroundStyle(Color.ftTextSecondary)
                }
                .frame(minHeight: 64)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Kendinle sohbet başlatır")
        } else {
            satir
        }
    }

    private var satir: some View {
        HStack(spacing: 12) {
            FriendIdentity(profile: profile)
            Spacer()
            switch friends.relation(to: profile.userID) {
            case .me:
                EmptyView()
            case .friend:
                Label("Arkadaşsınız", systemImage: "checkmark")
                    .font(.subheadline)
                    .foregroundStyle(Color.ftTextSecondary)
            case .requestSent:
                Text("İstek gönderildi").font(.subheadline).foregroundStyle(Color.ftTextSecondary)
            case .requestReceived:
                actionButton("Kabul et")
            case .none:
                actionButton("Ekle")
            }
        }
        .frame(minHeight: 64)
    }

    private func actionButton(_ title: String) -> some View {
        Button {
            Task { await friends.add(profile) }
        } label: {
            if friends.busy.contains(profile.userID) {
                ProgressView().controlSize(.small)
            } else {
                Text(title)
            }
        }
        .buttonStyle(.klasikDolgu)
        .disabled(friends.busy.contains(profile.userID))
        .accessibilityLabel("\(profile.displayName) kişisini \(title == "Ekle" ? "arkadaş olarak ekle" : "kabul et")")
    }
}

/// Gelen istek: Kabul et / Reddet.
struct FriendRequestRow: View {
    let request: FriendRequest
    let friends: FriendsViewModel
    var onAccepted: () -> Void = {}

    var body: some View {
        let busy = friends.busy.contains(request.from.userID)
        HStack(spacing: 10) {
            FriendIdentity(profile: request.from)
            Spacer(minLength: 4)
            if busy {
                ProgressView().controlSize(.small)
            } else {
                Button {
                    Task { await friends.remove(request) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(KlasikRenk.eksen)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(request.from.displayName) isteğini reddet")

                Button {
                    Task {
                        if await friends.accept(request) { onAccepted() }
                    }
                } label: {
                    Text("Kabul et")
                }
                .buttonStyle(.klasikDolgu)
                .accessibilityLabel("\(request.from.displayName) isteğini kabul et")
            }
        }
    }
}
