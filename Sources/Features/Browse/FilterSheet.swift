import SwiftUI

struct FilterSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var draft: BrowseQuery
    @State private var chipQuery = ""
    let taxonomies: [String: [TaxonomyItem]]
    let onApply: (BrowseQuery) -> Void

    init(query: BrowseQuery, taxonomies: [String: [TaxonomyItem]], onApply: @escaping (BrowseQuery) -> Void) {
        _draft = State(initialValue: query)
        self.taxonomies = taxonomies
        self.onApply = onApply
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Urutan & format") {
                    Picker("Urutan", selection: $draft.sort) {
                        Text("Update terbaru").tag("latest")
                        Text("Seri terbaru").tag("new_manga")
                        Text("Paling populer").tag("popularity")
                        Text("Rating tertinggi").tag("rating")
                        Text("A-Z").tag("title")
                    }
                    Picker("Arah", selection: $draft.order) {
                        Text("Menurun").tag("desc")
                        Text("Menaik").tag("asc")
                    }
                    pickerRow(title: "Format", value: $draft.format, options: ["manhua": "Manhua", "manhwa": "Manhwa", "manga": "Manga"])
                    pickerRow(title: "Sumber", value: $draft.type, options: ["project": "Project", "mirror": "Mirror"])
                    pickerRow(title: "Status", value: $draft.status, options: ["ongoing": "Ongoing", "completed": "Tamat", "hiatus": "Hiatus"])
                }

                Section("Minimal chapter") {
                    Picker("Minimal chapter", selection: Binding(
                        get: { draft.minChapters ?? 0 },
                        set: { draft.minChapters = $0 == 0 ? nil : $0 }
                    )) {
                        Text("Semua").tag(0)
                        Text("10").tag(10)
                        Text("50").tag(50)
                        Text("100").tag(100)
                        Text("200").tag(200)
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    TextField("Cari genre atau tema", text: $chipQuery)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                FilterChipSection(title: "Genre", items: taxonomies["genre"] ?? [], query: chipQuery, selection: $draft.genres)
                FilterChipSection(title: "Tema", items: taxonomies["theme"] ?? [], query: chipQuery, selection: $draft.themes)
                FilterChipSection(title: "Subformat", items: taxonomies["subformat"] ?? [], query: chipQuery, selection: $draft.subformats)

                Section("Author / Artist") {
                    TextField("Author", text: Binding(
                        get: { draft.author ?? "" },
                        set: { draft.author = $0.isEmpty ? nil : $0 }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    TextField("Artist", text: Binding(
                        get: { draft.artist ?? "" },
                        set: { draft.artist = $0.isEmpty ? nil : $0 }
                    ))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                }

                Section {
                    Button {
                        onApply(draft)
                        dismiss()
                    } label: {
                        Text("Tampilkan hasil")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Hapus semua", role: .destructive) {
                        draft = BrowseQuery()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Filter")
            .scrollContentBackground(.hidden)
            .background { AppBackground() }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.Common.reset) {
                        draft = BrowseQuery()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.Common.apply) {
                        onApply(draft)
                        dismiss()
                    }
                }
            }
        }
    }

    private func pickerRow(title: String, value: Binding<String?>, options: [(key: String, label: String)]) -> some View {
        Picker(title, selection: Binding(
            get: { value.wrappedValue ?? "all" },
            set: { value.wrappedValue = $0 == "all" ? nil : $0 }
        )) {
            Text("Semua").tag("all")
            ForEach(options, id: \.key) { option in
                Text(option.label).tag(option.key)
            }
        }
    }

    private func pickerRow(title: String, value: Binding<String?>, options: [String: String]) -> some View {
        let ordered = options.keys.sorted().map { (key: $0, label: options[$0] ?? $0) }
        return pickerRow(title: title, value: value, options: ordered)
    }

    private func toggle(_ slug: String, in selection: Binding<[String]>) {
        var current = selection.wrappedValue
        if let index = current.firstIndex(of: slug) {
            current.remove(at: index)
        } else {
            current.append(slug)
        }
        selection.wrappedValue = current
    }
}


private struct FilterChipSection: View {
    let title: String
    let items: [TaxonomyItem]
    let query: String
    @Binding var selection: [String]
    @State private var expanded = false

    private var filtered: [TaxonomyItem] {
        let key = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return items }
        return items.filter { ($0.name ?? "").localizedCaseInsensitiveContains(key) }
    }

    var body: some View {
        let list = filtered
        let visible = expanded ? list : Array(list.prefix(14))
        Section(title) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(visible) { item in
                    if let slug = item.slug {
                        FilterChip(title: item.name ?? slug, isOn: selection.contains(slug)) {
                            toggle(slug)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
            if list.count > 14 {
                Button(expanded ? "Tutup" : "+\(list.count - 14) lainnya") {
                    expanded.toggle()
                }
                .font(.caption)
            }
        }
    }

    private func toggle(_ slug: String) {
        if let index = selection.firstIndex(of: slug) {
            selection.remove(at: index)
        } else {
            selection.append(slug)
        }
    }
}
