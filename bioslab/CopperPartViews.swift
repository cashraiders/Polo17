import SwiftUI

struct CopperCatalogHome: View {
    let session: CopperSession
    @State private var slot: BenchSlot?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let counts = session.catalog.countsBySlot
        CopperScroll {
            CopperHeader(title: "Component catalog", subtitle: "Keep the specifications you enter available for every build.",
                         accent: CopperInk.mint) {
                EmptyView()
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 290 : 142), spacing: 10)], spacing: 10) {
                ForEach(BenchSlot.catalogSlots) { category in
                    Button {
                        slot = category
                    } label: {
                        categoryTile(category, count: counts[category, default: 0])
                    }
                }
            }
        }
        .navigationTitle("My parts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .sheet(item: $slot) { slot in
            CopperRackView(session: session, slot: slot, installing: false)
        }
    }

    private func categoryTile(_ category: BenchSlot, count: Int) -> some View {
        let tint = category.catalogAccent
        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .top) {
                CopperIconTile(symbol: category.symbol, color: tint, size: 37)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CopperInk.mist)
                    .accessibilityHidden(true)
            }
            Text(category.catalogTitle)
                .foregroundStyle(CopperInk.chalk)
                .font(.subheadline.weight(.semibold))
            Text("\(count) saved")
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(CopperInk.silver)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .padding(12)
        .modifier(CopperPanel())
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct CopperRackView: View {
    let session: CopperSession
    let slot: BenchSlot
    var installing = true
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var compatibleOnly = false
    @State private var editor: EditorRoute?
    @State private var deletion: CopperPart?
    @State private var confirmDeletion = false
    @State private var closeAfterEditor = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        let selectedID = installing ? session.part(slot)?.id : nil
        let shelf = session.catalogShelf(for: slot)
        let hardware = compatibleOnly ? session.assembly.map(CopperHardware.init) : nil
        let results = shelf.search(query, in: slot, compatibleWith: hardware)

        CopperSheetFrame(title: installing ? slot.title : slot.catalogTitle, spacing: 11) {
            Button {
                editor = EditorRoute()
            } label: {
                Label("Add component", systemImage: "plus")
            }
            .buttonStyle(CopperPrimary(fill: slot.catalogAccent))
            .accessibilityIdentifier("add-component")

            if shelf.entries.isEmpty {
                CopperEmptyState(title: "Your catalog is empty here",
                                 detail: "Add a component with the name and specs you want to use in your builds.",
                                 symbol: slot.symbol)
            } else {
                filters
                HStack {
                    CopperCaption(title: results.count == 1 ? "1 matching part" : "\(results.count) matching parts")
                        .accessibilityIdentifier("catalog-result-count")
                    Spacer(minLength: 8)
                    if selectedID != nil {
                        Button {
                            session.fit(nil, to: slot)
                            dismiss()
                        } label: {
                            Text("Remove from build")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CopperInk.copper)
                                .frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("empty-slot")
                    }
                }
                if results.isEmpty {
                    CopperEmptyState(title: "No matching components",
                                     detail: compatibleOnly ? "Try another search or turn off the compatibility filter."
                                             : "Search for a model name or a specification.",
                                     symbol: "magnifyingglass")
                        .accessibilityIdentifier("catalog-empty-results")
                }
                ForEach(results) { entry in
                    option(entry, selected: selectedID == entry.id)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $editor, onDismiss: {
            if closeAfterEditor {
                closeAfterEditor = false
                dismiss()
            }
        }) { route in
            CopperPartEditor(draft: CopperPartDraft(slot: slot, existing: route.part),
                             editing: route.part != nil,
                             installing: installing && route.part == nil) { part in
                let install = installing && route.part == nil
                session.savePart(part, installIn: install ? slot : nil)
                closeAfterEditor = install
                editor = nil
            }
        }
        .confirmationDialog("Delete this component?", isPresented: $confirmDeletion, titleVisibility: .visible) {
            Button("Delete component", role: .destructive) {
                if let deletion { session.removePart(deletion) }
                deletion = nil
            }
            Button("Cancel", role: .cancel) { deletion = nil }
        } message: {
            if let deletion {
                let count = session.buildsUsingPart(deletion)
                Text(count == 0 ? "This removes \(deletion.name) from your catalog."
                     : "This removes \(deletion.name) from your catalog and from \(count) \(count == 1 ? "build" : "builds").")
            }
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(searchFocused ? slot.catalogAccent : CopperInk.mist)
                    .accessibilityHidden(true)
                TextField("Search by name or spec", text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .onSubmit { searchFocused = false }
                    .accessibilityIdentifier("catalog-search")
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(CopperInk.mist)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 11)
            .frame(minHeight: 44)
            .background(CopperInk.deep, in: RoundedRectangle(cornerRadius: 11))
            .overlay {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(searchFocused ? slot.catalogAccent : CopperInk.border)
                    .allowsHitTesting(false)
            }
            if installing {
                Toggle(isOn: $compatibleOnly) {
                    Label("Fits installed parts", systemImage: "checkmark.shield")
                        .labelStyle(.titleAndIcon)
                }
                .tint(slot.catalogAccent)
                .frame(minHeight: 44)
                .accessibilityIdentifier("catalog-fit-filter")
            }
        }
        .font(.subheadline.weight(.semibold))
        .padding(12)
        .modifier(CopperPanel())
    }

    private func option(_ entry: CopperCatalogShelf.Entry, selected: Bool) -> some View {
        let part = entry.part
        return HStack(spacing: 6) {
            Button {
                if installing {
                    session.fit(part, to: slot)
                    dismiss()
                } else {
                    editor = EditorRoute(part: part)
                }
            } label: {
                HStack(spacing: 10) {
                    CopperIconTile(symbol: slot.symbol, color: slot.catalogAccent, size: 32)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(part.name)
                            .font(.headline)
                            .foregroundStyle(CopperInk.chalk)
                        Text(entry.detail)
                            .font(.footnote)
                            .foregroundStyle(CopperInk.silver)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(slot.catalogAccent)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .accessibilityAddTraits(selected ? [.isSelected] : [])
            .accessibilityIdentifier("catalog-part-\(part.name)")

            Menu {
                if installing {
                    Button("Edit specs", systemImage: "pencil") { editor = EditorRoute(part: part) }
                }
                Button("Delete from catalog", systemImage: "trash", role: .destructive) {
                    deletion = part
                    confirmDeletion = true
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CopperInk.silver)
                    .frame(width: 44, height: 44)
                    .background(CopperInk.elevated, in: Circle().inset(by: 6))
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Actions for \(part.name)")
        }
        .padding(11)
        .modifier(CopperPanel(accent: selected ? slot.catalogAccent : nil))
    }

    private struct EditorRoute: Identifiable {
        let id = UUID()
        var part: CopperPart?
    }
}

struct CopperPartEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: CopperPartDraft
    let editing: Bool
    let installing: Bool
    let save: (CopperPart) -> Void
    @State private var validationMessage: String?
    @FocusState private var activeField: Field?

    var body: some View {
        NavigationStack {
            CopperScroll {
                HStack(spacing: 11) {
                    CopperIconTile(symbol: draft.slot.symbol, color: draft.slot.catalogAccent, size: 42)
                    CopperSectionTitle(title: draft.slot == .primary ? "Drive specifications" : "\(draft.slot.title) specifications")
                }
                VStack(alignment: .leading, spacing: 15) {
                    input("Component name", text: $draft.name, field: .name)
                    if draft.slot != .supply {
                        input("Peak draw (W)", text: $draft.draw, field: .draw, numeric: true)
                    }
                    specifications
                }
                .padding(14)
                .modifier(CopperPanel())

                if let validationMessage {
                    Label(validationMessage, systemImage: "exclamationmark.circle")
                        .font(.subheadline)
                        .foregroundStyle(CopperInk.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(CopperInk.red.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
                        .accessibilityIdentifier("component-validation")
                }
                Button(action: submit) {
                    Label(installing ? "Save and install" : editing ? "Save changes" : "Save component",
                          systemImage: "checkmark")
                }
                .buttonStyle(CopperPrimary(fill: draft.slot.catalogAccent))
                .accessibilityIdentifier("save-component")
            }
            .navigationTitle(editing ? "Edit component" : "Add component")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { activeField = nil }
                        .accessibilityIdentifier("component-keyboard-done")
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: draft) { _, _ in validationMessage = nil }
        .preferredColorScheme(.dark)
        .tint(CopperInk.mint)
    }

    @ViewBuilder private var specifications: some View {
        switch draft.slot {
        case .processor:
            input("Socket", text: $draft.socket, field: .socket)
            input("Memory controller speed (MT/s)", text: $draft.memoryBase, field: .base, numeric: true)
            Toggle("Integrated graphics", isOn: $draft.integratedGraphics)
                .accessibilityIdentifier("component-integrated")
        case .board:
            input("Socket", text: $draft.socket, field: .socket)
            choice("Memory generation", values: MemoryBus.allCases, selection: $draft.memory, id: "component-memory")
            input("Maximum memory speed (MT/s)", text: $draft.memoryLimit, field: .limit, numeric: true)
            input("NVMe slots", text: $draft.nvmeSlots, field: .nvme, numeric: true)
            input("SATA ports", text: $draft.sataPorts, field: .sata, numeric: true)
        case .graphics:
            EmptyView()
        case .memory:
            choice("Memory generation", values: MemoryBus.allCases, selection: $draft.memory, id: "component-memory")
            input("Capacity (GB)", text: $draft.capacity, field: .capacity, numeric: true)
            input("JEDEC speed (MT/s)", text: $draft.memoryBase, field: .base, numeric: true)
            input("Rated speed (MT/s)", text: $draft.ratedTransfer, field: .rated, numeric: true)
        case .primary, .secondary:
            choice("Drive interface", values: DriveLink.allCases, selection: $draft.driveLink, id: "component-interface")
            input("Capacity (GB)", text: $draft.capacity, field: .capacity, numeric: true)
            choice("Boot support", values: DriveBootSupport.allCases, selection: $draft.boot, id: "component-boot")
        case .supply:
            input("Rated output (W)", text: $draft.capacity, field: .capacity, numeric: true)
        case .cooler:
            input("Supported sockets, separated by commas", text: $draft.mounts, field: .mounts)
            input("Thermal class (W)", text: $draft.capacity, field: .capacity, numeric: true)
        }
    }

    private func input(_ title: String, text: Binding<String>, field: Field,
                       numeric: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(CopperInk.silver)
                .accessibilityHidden(true)
            TextField(title, text: text, prompt: Text(""))
                .labelsHidden()
                .font(numeric ? .system(.subheadline, design: .monospaced) : .subheadline)
                .padding(11)
                .frame(minHeight: 44)
                .background(CopperInk.deep, in: RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(activeField == field ? draft.slot.catalogAccent : CopperInk.border)
                        .allowsHitTesting(false)
                }
                .keyboardType(numeric ? .numberPad : .default)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($activeField, equals: field)
                .onSubmit { activeField = nil }
                .accessibilityLabel(title)
                .accessibilityIdentifier("component-\(field.rawValue)")
        }
    }

    private func choice<Value: RawRepresentable & Hashable>(
        _ title: String, values: [Value], selection: Binding<Value?>, id: String
    ) -> some View where Value.RawValue == String {
        Picker(title, selection: selection) {
            Text("Choose").tag(nil as Value?)
            ForEach(values, id: \.self) { value in
                Text(value.rawValue).tag(Optional(value))
            }
        }
        .pickerStyle(.menu)
        .frame(minHeight: 44)
        .accessibilityIdentifier(id)
    }

    private func submit() {
        activeField = nil
        do {
            save(try draft.validatedPart())
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private enum Field: String {
        case name, draw, socket, base, limit, nvme, sata, capacity, rated, mounts
    }
}

private extension BenchSlot {
    var catalogAccent: Color {
        switch self {
        case .processor, .graphics, .primary, .secondary: CopperInk.mint
        case .board, .memory: CopperInk.lavender
        case .supply, .cooler: CopperInk.copper
        }
    }
}
