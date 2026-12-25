// What dialogs, sheets and file dialogs can be told besides their text.

import Foundation

// MARK: Alerts and confirmation dialogs

public struct DialogSeverity: Equatable, Sendable {
    private let name: String
    nonisolated public static let automatic = DialogSeverity(name: "automatic")
    nonisolated public static let standard = DialogSeverity(name: "standard")
    nonisolated public static let critical = DialogSeverity(name: "critical")
}

struct _DialogOptions {
    var icon: Image?
    var severity = DialogSeverity.automatic
    var suppression: (title: Text, isSuppressed: Binding<Bool>)?
    /// Called once a button of the dialog has done its work.
    var chosen: (@MainActor (ButtonRole?) -> Void)?

    /// The symbol above the title.
    var symbolName: String? {
        if case .systemSymbol(let name)? = icon?.source { return name }
        return icon == nil && severity == .critical ? "exclamationmark.triangle.fill" : nil
    }

    @MainActor @ViewBuilder var suppressionToggle: some View {
        if let suppression {
            Toggle(suppression.title.content, isOn: suppression.isSuppressed).toggleStyle(.checkbox)
        }
    }
}

private struct _DialogOptionsKey: EnvironmentKey { static var defaultValue: _DialogOptions { _DialogOptions() } }

extension EnvironmentValues {
    var dialogOptions: _DialogOptions {
        get { self[_DialogOptionsKey.self] }
        set { self[_DialogOptionsKey.self] = newValue }
    }
}

extension View {
    /// Outside of the dialog that it is for. Android shows symbols; GNOME's dialogs have no icon.
    public func dialogIcon(_ icon: Image?) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.dialogOptions) { $0.icon = icon }
    }

    /// Outside of the dialog that it is for. A critical one has a warning sign, where dialogs have icons.
    public func dialogSeverity(_ severity: DialogSeverity) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.dialogOptions) { $0.severity = severity }
    }

    /// A box to tick in the dialog that this is outside of. The app decides what it means.
    public func dialogSuppressionToggle(_ label: Text, isSuppressed: Binding<Bool>) -> some View {
        transformEnvironment(\.dialogOptions) { $0.suppression = (label, isSuppressed) }
    }

    public func dialogSuppressionToggle(_ titleKey: LocalizedStringKey, isSuppressed: Binding<Bool>) -> some View {
        dialogSuppressionToggle(Text(titleKey), isSuppressed: isSuppressed)
    }

    @_disfavoredOverload
    public func dialogSuppressionToggle<S: StringProtocol>(_ title: S, isSuppressed: Binding<Bool>) -> some View {
        dialogSuppressionToggle(Text(verbatim: String(title)), isSuppressed: isSuppressed)
    }

    public func dialogSuppressionToggle(isSuppressed: Binding<Bool>) -> some View {
        dialogSuppressionToggle(Text(verbatim: "Don't ask again"), isSuppressed: isSuppressed)
    }

    /// Only a Mac waits for dialogs before it quits an app.
    public func dialogPreventsAppTermination(_ prevents: Bool?) -> some View { self }
    public func presentationPreventsAppTermination(_ prevents: Bool?) -> some View { self }
}

extension Scene {
    public func dialogIcon(_ icon: Image?) -> some Scene { _EnvironmentScene(content: self) { $0.dialogOptions.icon = icon } }

    public func dialogSeverity(_ severity: DialogSeverity) -> some Scene {
        _EnvironmentScene(content: self) { $0.dialogOptions.severity = severity }
    }

    public func dialogSuppressionToggle(_ label: Text, isSuppressed: Binding<Bool>) -> some Scene {
        _EnvironmentScene(content: self) { $0.dialogOptions.suppression = (label, isSuppressed) }
    }

    public func dialogSuppressionToggle(_ titleKey: LocalizedStringKey, isSuppressed: Binding<Bool>) -> some Scene {
        dialogSuppressionToggle(Text(titleKey), isSuppressed: isSuppressed)
    }

    @_disfavoredOverload
    public func dialogSuppressionToggle<S: StringProtocol>(_ title: S, isSuppressed: Binding<Bool>) -> some Scene {
        dialogSuppressionToggle(Text(verbatim: String(title)), isSuppressed: isSuppressed)
    }

    public func dialogSuppressionToggle(isSuppressed: Binding<Bool>) -> some Scene {
        dialogSuppressionToggle(Text(verbatim: "Don't ask again"), isSuppressed: isSuppressed)
    }
}

/// The older form of a confirmation dialog.
public struct ActionSheet {
    public typealias Button = Alert.Button
    let title: Text
    let message: Text?
    let buttons: [Button]

    public init(title: Text, message: Text? = nil, buttons: [Button] = [.cancel()]) {
        (self.title, self.message, self.buttons) = (title, message, buttons)
    }

    @MainActor @ViewBuilder fileprivate var actions: some View {
        ForEach(Array(buttons.enumerated()), id: \.offset) { _, button in
            TepCore.Button(role: button.role, action: { button.action?() }) { Text(verbatim: button.label) }
        }
    }
}

extension View {
    public func actionSheet(isPresented: Binding<Bool>, content: () -> ActionSheet) -> some View {
        let sheet = content()
        return confirmationDialog(sheet.title, isPresented: isPresented, titleVisibility: .visible) { sheet.actions } message: { sheet.message }
    }

    public func actionSheet<T: Identifiable>(item: Binding<T?>, content: (T) -> ActionSheet) -> some View {
        let isPresented = Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
        let sheet = item.wrappedValue.map(content) ?? ActionSheet(title: Text(verbatim: ""))
        return actionSheet(isPresented: isPresented) { sheet }
    }
}

// MARK: Asking before a window closes

private struct _DismissalQuestion<Content: View, Actions: View, Message: View>: View {
    let content: Content
    let title: Text
    let shouldPresent: Bool
    let actions: Actions
    let message: Message
    @Environment(\.hostWindow) private var window
    @State private var id = UUID()
    @State private var isAsking = false
    @State private var proceed: (@MainActor () -> Void)?

    init(content: Content, title: Text, shouldPresent: Bool, actions: Actions, message: Message) {
        (self.content, self.title, self.shouldPresent) = (content, title, shouldPresent)
        (self.actions, self.message) = (actions, message)
    }

    private func register() {
        guard shouldPresent else {
            window?.closeQuestions[id] = nil
            return
        }
        window?.closeQuestions[id] = { later in
            proceed = later
            isAsking = true
        }
    }

    private func choose(_ role: ButtonRole?) {
        guard role != .cancel else { return }
        window?.closeQuestions[id] = nil
        proceed?()
    }

    var body: some View {
        content
            .confirmationDialog(title, isPresented: $isAsking, titleVisibility: .visible) {
                actions.transformEnvironment(\.dialogOptions) { options in
                    options.chosen = { choose($0) }
                }
            } message: {
                message
            }
            .onChange(of: shouldPresent, initial: true) { register() }
            .onDisappear { window?.closeQuestions[id] = nil }
    }
}

extension View {
    /// Asks before the window closes, if `shouldPresent`. A button that isn't for cancelling lets it close.
    public func dismissalConfirmationDialog<A: View, M: View>(
        _ title: Text, shouldPresent: Bool, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        #if !os(Linux)
        _hasNoEffectYet()
        #endif
        return _DismissalQuestion(content: self, title: title, shouldPresent: shouldPresent, actions: actions(), message: message())
    }

    public func dismissalConfirmationDialog<A: View>(_ title: Text, shouldPresent: Bool, @ViewBuilder actions: () -> A) -> some View {
        dismissalConfirmationDialog(title, shouldPresent: shouldPresent, actions: actions) { EmptyView() }
    }

    public func dismissalConfirmationDialog<A: View, M: View>(
        _ titleKey: LocalizedStringKey, shouldPresent: Bool, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        dismissalConfirmationDialog(Text(titleKey), shouldPresent: shouldPresent, actions: actions, message: message)
    }

    public func dismissalConfirmationDialog<A: View>(
        _ titleKey: LocalizedStringKey, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View {
        dismissalConfirmationDialog(Text(titleKey), shouldPresent: shouldPresent, actions: actions)
    }

    @_disfavoredOverload
    public func dismissalConfirmationDialog<S: StringProtocol, A: View, M: View>(
        _ title: S, shouldPresent: Bool, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        dismissalConfirmationDialog(Text(verbatim: String(title)), shouldPresent: shouldPresent, actions: actions, message: message)
    }

    @_disfavoredOverload
    public func dismissalConfirmationDialog<S: StringProtocol, A: View>(
        _ title: S, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View {
        dismissalConfirmationDialog(Text(verbatim: String(title)), shouldPresent: shouldPresent, actions: actions)
    }
}

// MARK: Sheets

public struct PresentationSizingRoot {
    let size: CGSize
    /// The content isn't measured before it is shown: this is the size of a form, where nothing is proposed.
    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize { proposal.replacingUnspecifiedDimensions(by: size) }
}

public struct PresentationSizingContext {}

/// How large a sheet is in a window that is larger.
public protocol PresentationSizing {
    /// What has no size is as large as the content.
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize
}

public struct AutomaticPresentationSizing: PresentationSizing, Sendable {
    nonisolated public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: 520, height: 560)
    }
}

public struct FormPresentationSizing: PresentationSizing, Sendable {
    nonisolated public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: 520, height: 560)
    }
}

public struct PagePresentationSizing: PresentationSizing, Sendable {
    nonisolated public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: 840, height: 760)
    }
}

public struct FittedPresentationSizing: PresentationSizing, Sendable {
    nonisolated public init() {}
    public func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize { .unspecified }
}

private struct _PartlyFittedSizing<Base: PresentationSizing>: PresentationSizing {
    let base: Base
    let horizontal: Bool, vertical: Bool
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        let size = base.proposedSize(for: root, context: context)
        return ProposedViewSize(width: horizontal ? nil : size.width, height: vertical ? nil : size.height)
    }
}

extension PresentationSizing where Self == AutomaticPresentationSizing { public static var automatic: Self { Self() } }
extension PresentationSizing where Self == FormPresentationSizing { public static var form: Self { Self() } }
extension PresentationSizing where Self == PagePresentationSizing { public static var page: Self { Self() } }
extension PresentationSizing where Self == FittedPresentationSizing { public static var fitted: Self { Self() } }

extension PresentationSizing {
    public func fitted(horizontal: Bool, vertical: Bool) -> some PresentationSizing {
        _PartlyFittedSizing(base: self, horizontal: horizontal, vertical: vertical)
    }

    /// Sheets keep the size they opened with.
    public func sticky(horizontal: Bool = false, vertical: Bool = false) -> some PresentationSizing { self }

    var resolved: PresentationSize {
        let size = proposedSize(for: PresentationSizingRoot(size: CGSize(width: 520, height: 560)), context: PresentationSizingContext())
        func points(_ length: CGFloat?) -> Double? { length.flatMap { $0.isFinite ? max(1, Double($0)) : 10_000 } }
        return PresentationSize(width: points(size.width), height: points(size.height))
    }
}

/// The size of a sheet; nil is that of the content.
public struct PresentationSize: Equatable, Hashable, Sendable {
    public var width: Double?
    public var height: Double?
}

/// A height that an app computes: `.custom(MyDetent.self)`.
public protocol CustomPresentationDetent {
    /// nil when the sheet can't have it now.
    @MainActor static func height(in context: Self.Context) -> CGFloat?
}

extension CustomPresentationDetent { public typealias Context = PresentationDetent.Context }

extension PresentationDetent {
    @dynamicMemberLookup
    public struct Context {
        let environment: EnvironmentValues
        /// The height of a sheet that is all open.
        public var maxDetentValue: CGFloat { environment.viewportHeight }
        public subscript<T>(dynamicMember keyPath: KeyPath<EnvironmentValues, T>) -> T { environment[keyPath: keyPath] }
    }

    public static func custom<D: CustomPresentationDetent>(_ type: D.Type) -> PresentationDetent {
        PresentationDetent(description: "custom(\(String(reflecting: type)))", compute: { type.height(in: $0) })
    }
}

public struct PresentationContentInteraction: Equatable, Sendable {
    private let name: String
    nonisolated public static let automatic = PresentationContentInteraction(name: "automatic")
    nonisolated public static let resizes = PresentationContentInteraction(name: "resizes")
    nonisolated public static let scrolls = PresentationContentInteraction(name: "scrolls")
}

public struct PresentationPlacement: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = PresentationPlacement(name: "automatic")
    nonisolated public static let leading = PresentationPlacement(name: "leading")
    nonisolated public static let center = PresentationPlacement(name: "center")
    nonisolated public static let trailing = PresentationPlacement(name: "trailing")
}

extension View {
    /// Android's sheets scroll their content first; elsewhere sheets aren't resized by dragging.
    public func presentationContentInteraction(_ behavior: PresentationContentInteraction) -> some View {
        if behavior == .resizes { _hasNoEffectYet() }
        return self
    }

    public func presentationPlacement(_ placement: PresentationPlacement) -> some View {
        if placement != .automatic, placement != .center { _hasNoEffectYet() }
        return self
    }
}

// MARK: File dialogs

public struct FileDialogBrowserOptions: OptionSet, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    nonisolated public static let enumeratePackages = FileDialogBrowserOptions(rawValue: 1)
    nonisolated public static let includeHiddenFiles = FileDialogBrowserOptions(rawValue: 2)
    nonisolated public static let displayFileExtensions = FileDialogBrowserOptions(rawValue: 4)
}

extension View {
    /// The folder that a dialog opens in. On Linux.
    public func fileDialogDefaultDirectory(_ defaultDirectory: URL?) -> some View {
        #if !os(Linux)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.fileDialogLabels) { $0.directory = defaultDirectory }
    }

    /// Dialogs with the same name open where the last one of them was left. On Linux; Android does that by itself.
    public func fileDialogCustomizationID(_ id: String) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.fileDialogLabels) { $0.customizationID = id }
    }

    /// Dialogs show extensions, and look into folders whatever their name; hidden files are up to the person.
    public func fileDialogBrowserOptions(_ options: FileDialogBrowserOptions) -> some View {
        if options.contains(.includeHiddenFiles) { _hasNoEffectYet() }
        return self
    }

    /// Only a Mac has aliases. Other links are always followed.
    public func fileDialogImportsUnresolvedAliases(_ imports: Bool) -> some View { self }

    /// The dialogs of other systems only filter by type.
    public func fileDialogURLEnabled(_ predicate: Predicate<URL>) -> some View {
        _hasNoEffectYet()
        return self
    }

    /// The hosts have words of their own beside the name.
    public func fileExporterFilenameLabel(_ label: Text?) -> some View { self }
    public func fileExporterFilenameLabel(_ labelKey: LocalizedStringKey) -> some View { self }
    @_disfavoredOverload
    public func fileExporterFilenameLabel<S: StringProtocol>(_ label: S) -> some View { self }

    /// Asks for a folder and moves the file there. On Android, asks for the new place of the file itself.
    public func fileMover(
        isPresented: Binding<Bool>, file: URL?, onCompletion: @escaping @MainActor (Result<URL, any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View {
        fileMover(isPresented: isPresented, files: file.map { [$0] } ?? [], onCompletion: { result in
            onCompletion(result.flatMap { urls in urls.first.map { .success($0) } ?? .failure(FileDialogError.cancelled) })
        }, onCancellation: onCancellation)
    }

    public func fileMover<C: Collection>(
        isPresented: Binding<Bool>, files: C, onCompletion: @escaping @MainActor (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping @MainActor () -> Void = {}
    ) -> some View where C.Element == URL {
        let files = Array(files)
        return FileDialogModifierView(
            content: self, isPresented: isPresented, isReady: !files.isEmpty,
            request: FileDialogRequest(mode: .open, allowedContentTypes: [.folder]),
            present: { handler, request, finish in
                handler.move(files, request) { result in
                    finish()
                    if case .failure(let error) = result, error.isFileDialogCancellation { onCancellation() } else { onCompletion(result) }
                }
            },
            fail: { onCompletion(.failure($0)) }
        )
    }
}

private extension URL {
    /// A file in this folder with the name, or "name 2" and so on when there is one.
    func appendingFileNumbered(_ name: String) -> URL {
        // A name isn't a path.
        let name = (name as NSString).lastPathComponent, base = (name as NSString).deletingPathExtension, ending = (name as NSString).pathExtension
        var url = appendingPathComponent(name), number = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = appendingPathComponent("\(base) \(number)" + (ending.isEmpty ? "" : ".\(ending)"))
            number += 1
        }
        return url
    }
}

extension FileDialogHandler {
    public var movesIntoFolders: Bool { true }

    /// Saves the files in a folder that the person chooses, or each where they say. Never over a file that is there.
    func export(
        _ files: [(name: String, data: Data)], _ contentTypes: [UTType], _ request: FileDialogRequest,
        completion: @escaping @MainActor (Result<[URL], any Error>) -> Void
    ) {
        guard !movesIntoFolders else {
            return present(request) { result in
                completion(result.flatMap { folders in
                    guard let folder = folders.first else { return .failure(FileDialogError.cancelled) }
                    return Result {
                        try files.map { file in
                            let target = folder.appendingFileNumbered(file.name)
                            try file.data.write(to: target, options: .withoutOverwriting)
                            return target
                        }
                    }
                })
            }
        }
        func next(_ rest: ArraySlice<(name: String, data: Data)>, _ saved: [URL]) {
            guard let file = rest.first else { return completion(.success(saved)) }
            save(file.data, FileDialogRequest(mode: .save, allowedContentTypes: contentTypes, defaultFilename: file.name)) { result in
                switch result {
                case .failure(let error): completion(.failure(error))
                case .success(let url): next(rest.dropFirst(), saved + [url])
                }
            }
        }
        next(files[...], [])
    }

    fileprivate func move(_ files: [URL], _ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
        guard !movesIntoFolders else {
            return present(request) { result in
                completion(result.flatMap { folders in
                    guard let folder = folders.first else { return .failure(FileDialogError.cancelled) }
                    return Result {
                        try files.map { file in
                            let target = folder.appendingPathComponent(file.lastPathComponent)
                            if target.standardizedFileURL != file.standardizedFileURL { try FileManager.default.moveItem(at: file, to: target) }
                            return target
                        }
                    }
                })
            }
        }
        // One dialog after the other, each for the new place of a file.
        func next(_ rest: ArraySlice<URL>, _ moved: [URL]) {
            guard let file = rest.first else { return completion(.success(moved)) }
            do {
                let data = try Data(contentsOf: file)
                let type = UTType(filenameExtension: file.pathExtension)
                let request = FileDialogRequest(mode: .save, allowedContentTypes: type.map { [$0] } ?? [], defaultFilename: file.lastPathComponent)
                save(data, request) { result in
                    switch result {
                    case .failure(let error): completion(.failure(error))
                    case .success(let url):
                        do {
                            try FileManager.default.removeItem(at: file)
                            next(rest.dropFirst(), moved + [url])
                        } catch { completion(.failure(error)) }
                    }
                }
            } catch { completion(.failure(error)) }
        }
        next(files[...], [])
    }
}
