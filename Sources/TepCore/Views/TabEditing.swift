// What people do with the tabs of a sidebar: show, hide and move them. The app keeps it with
// `.tabViewCustomization(_:)`.

import Foundation

/// A tab that people may change, which are those with a `.customizationID`.
struct _EditableTab: Identifiable {
    let id: String
    let title: String
    let systemImage: String?
    let isShown: Bool
}

struct _EditableTabs: Identifiable {
    let id: Int
    let title: String
    /// The section whose order they can change, if they can.
    let sectionID: String?
    var tabs: [_EditableTab]
}

@MainActor
enum _TabEditing {
    /// The tabs in the order that people gave those of each section. The ones it doesn't name stay where they are.
    static func ordered(_ entries: [_SelectionEntry], _ customization: TabViewCustomization?) -> [_SelectionEntry] {
        guard let customization, customization.hasOrders else { return entries }
        var result = entries, done: Set<String> = []
        for entry in entries {
            guard let sectionID = entry.section?.customizationID, done.insert(sectionID).inserted,
                  let order = customization[sectionID: sectionID] else { continue }
            let places = entries.indices.filter { index in
                entries[index].section?.customizationID == sectionID && entries[index].traits.customizationID.map(order.contains) == true
            }
            let rank = Dictionary(order.enumerated().map { ($1, $0) }) { first, _ in first }
            let sorted = places.map { entries[$0] }.sorted { rank[$0.traits.customizationID ?? ""] ?? 0 < rank[$1.traits.customizationID ?? ""] ?? 0 }
            for (place, tab) in zip(places, sorted) { result[place] = tab }
        }
        return result
    }

    /// Those that people can change in the sidebar, by section. `entries` are in order.
    static func groups(of entries: [_SelectionEntry], _ customization: TabViewCustomization) -> [_EditableTabs] {
        var groups: [_EditableTabs] = [], last: _TabSectionPart??
        for (index, entry) in entries.enumerated() {
            guard let id = entry.traits.customizationID, !entry.traits.isFixedInSidebar, !entry.traits.isHidden else { continue }
            let tab = _EditableTab(
                id: id, title: entry.title, systemImage: entry.systemImage,
                isShown: entry.traits.isVisible(in: .sidebar, customization: customization)
            )
            if let last, last === entry.section {
                groups[groups.count - 1].tabs.append(tab)
            } else {
                let section = entry.section
                groups.append(_EditableTabs(
                    id: index, title: section?.title ?? "", sectionID: section?.isFixed == false ? section?.customizationID : nil, tabs: [tab]
                ))
                last = .some(section)
            }
        }
        return groups
    }
}

/// Below the tabs of a sidebar.
struct _TabEditingButton: View {
    let groups: [_EditableTabs]
    /// How many tabs the sidebar shows, also those that can't be changed.
    let shownCount: Int
    let customization: Binding<TabViewCustomization>
    @State private var isEditing = false

    var body: some View {
        Button("Edit") { isEditing = true }
            .buttonStyle(.borderless)
            .accessibilityLabel("Edit Tabs")
            .sheet(isPresented: $isEditing) {
                _TabEditor(groups: groups, shownCount: shownCount, customization: customization) { isEditing = false }
            }
    }
}

private struct _TabEditor: View {
    let groups: [_EditableTabs]
    let shownCount: Int
    let customization: Binding<TabViewCustomization>
    let close: @MainActor () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Edit Tabs").font(.headline)
            List {
                ForEach(groups) { group in
                    Section(group.title) {
                        ForEach(group.tabs) { tab in row(tab) }
                            .onMove(perform: group.sectionID.map { id in { move(in: group, id, $0, $1) } })
                    }
                }
            }
            HStack {
                Button("Reset") {
                    customization.wrappedValue.resetVisibility()
                    customization.wrappedValue.resetSectionOrder()
                }
                Spacer()
                Button("Done", action: close).keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(minWidth: 280, minHeight: 320)
    }

    private func row(_ tab: _EditableTab) -> some View {
        Toggle(isOn: Binding(
            get: { tab.isShown },
            set: { customization.wrappedValue[sidebarVisibility: tab.id] = $0 ? .visible : .hidden }
        )) {
            if let image = tab.systemImage { Label(tab.title, systemImage: image) } else { Text(verbatim: tab.title) }
        }
        // One has to stay.
        .disabled(tab.isShown && shownCount < 2)
    }

    private func move(in group: _EditableTabs, _ sectionID: String, _ from: IndexSet, _ to: Int) {
        var order = group.tabs.map(\.id)
        order.move(fromOffsets: from, toOffset: to)
        customization.wrappedValue.setTabOrder(order, in: sectionID)
    }
}
