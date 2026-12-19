/// Cross-platform semantic icon mapping bridging Apple SF Symbols,
/// Windows Segoe Fluent Icons (WinUI 3 `FontIcon`), Linux Freedesktop / GNOME
/// symbolic icon names (GTK4 / libadwaita `GtkImage`), and Android Material Symbols
/// (Jetpack Compose `Icons.Rounded.*`).
public struct SemanticSymbol: Equatable, Hashable, Sendable {
    public let sfSymbol: String
    /// Segoe Fluent Icons glyph (Windows 11 system font); the fallback on WinUI.
    public let fluentGlyph: String
    public let freedesktopIconName: String
    public let materialIconName: String
    /// Fluent UI System Icons codepoints (MIT font bundled with StrataWinUI.Host): the outline
    /// (`FluentSystemIcons-Regular`) and filled (`FluentSystemIcons-Filled`) forms.
    public let fluentIconRegular: UInt32?
    public let fluentIconFilled: UInt32?
    /// True for `.fill` symbols: drawn from the filled font when it has the icon.
    public let prefersFilled: Bool

    public init(
        sfSymbol: String,
        fluentGlyph: String,
        freedesktopIconName: String,
        materialIconName: String,
        fluentIconRegular: UInt32? = nil,
        fluentIconFilled: UInt32? = nil,
        prefersFilled: Bool = false
    ) {
        self.sfSymbol = sfSymbol
        self.fluentGlyph = fluentGlyph
        self.freedesktopIconName = freedesktopIconName
        self.materialIconName = materialIconName
        self.fluentIconRegular = fluentIconRegular
        self.fluentIconFilled = fluentIconFilled
        self.prefersFilled = prefersFilled
    }

    /// The Fluent UI System Icons glyph for the WinUI host, as `r:<glyph>` (regular font) or
    /// `f:<glyph>` (filled font); nil when the symbol has no icon there (use `fluentGlyph`).
    public var fluentIconSpec: String? {
        func spec(_ prefix: String, _ codepoint: UInt32?) -> String? {
            codepoint.flatMap(Unicode.Scalar.init).map { prefix + String(Character($0)) }
        }
        if prefersFilled, let filled = spec("f:", fluentIconFilled) { return filled }
        return spec("r:", fluentIconRegular) ?? spec("f:", fluentIconFilled)
    }

    /// Looks up a symbol by SF Symbol name. Variants without an entry of their own resolve to
    /// their base symbol: `.fill` is ignored and trailing qualifiers are dropped one at a time
    /// (`trash.fill` → `trash`, `plus.circle.fill` → `plus`, `bell.badge` → `bell`), keeping the
    /// requested name in `sfSymbol`. Unknown names degrade to a neutral placeholder glyph/icon.
    public static func lookup(_ systemName: String) -> SemanticSymbol {
        if let exact = table[systemName] { return exact }
        let parts = systemName.split(separator: ".").map(String.init)
        let unfilled = parts.filter { $0 != "fill" }
        let wantsFill = unfilled.count != parts.count
        for candidate in [parts, unfilled] where !candidate.isEmpty {
            var components = candidate
            while !components.isEmpty {
                if let base = table[components.joined(separator: ".")] {
                    return SemanticSymbol(
                        sfSymbol: systemName,
                        fluentGlyph: base.fluentGlyph,
                        freedesktopIconName: base.freedesktopIconName,
                        materialIconName: base.materialIconName,
                        fluentIconRegular: base.fluentIconRegular,
                        fluentIconFilled: base.fluentIconFilled,
                        prefersFilled: base.prefersFilled || wantsFill
                    )
                }
                components.removeLast()
            }
        }
        return SemanticSymbol(
            sfSymbol: systemName,
            fluentGlyph: placeholderGlyph,
            freedesktopIconName: "image-missing-symbolic",
            materialIconName: "help_outline"
        )
    }

    private static func entry(
        _ name: String, _ glyph: String?, _ freedesktop: String, _ material: String,
        fluent: UInt32?, filled: UInt32?, preferFilled: Bool = false
    ) -> (String, SemanticSymbol) {
        (name, SemanticSymbol(
            sfSymbol: name, fluentGlyph: glyph ?? placeholderGlyph, freedesktopIconName: freedesktop,
            materialIconName: material, fluentIconRegular: fluent, fluentIconFilled: filled, prefersFilled: preferFilled
        ))
    }

    /// Segoe glyph for unknown symbols and those Segoe Fluent Icons has no counterpart for.
    static let placeholderGlyph = "\u{E946}"

    /// Common SF Symbols. Every glyph was checked by rendering it: Segoe Fluent Icons (`nil` where
    /// it has no faithful counterpart, e.g. `bookmark`, `map`) and Fluent UI System Icons at 20px
    /// (`Tools/symbols/*.json` map icon names to codepoints at the bundled fonts' revision).
    public static let table: [String: SemanticSymbol] = Dictionary(uniqueKeysWithValues: [
        entry("plus",                               "\u{E710}", "list-add-symbolic", "add", fluent: 0x0F109, filled: 0x0F109),
        entry("minus",                              "\u{E738}", "list-remove-symbolic", "remove", fluent: 0x0EBD0, filled: 0x0EBCA),
        entry("xmark",                              "\u{E711}", "window-close-symbolic", "close", fluent: 0x0F369, filled: 0x0F369),
        entry("checkmark",                          "\u{E73E}", "object-select-symbolic", "check", fluent: 0x0F294, filled: 0x0F294),
        entry("magnifyingglass",                    "\u{E721}", "system-search-symbolic", "search", fluent: 0x0F68F, filled: 0x0F699),
        entry("plus.magnifyingglass",               "\u{E8A3}", "zoom-in-symbolic", "zoom_in", fluent: 0x0F8C4, filled: 0x0F8DC),
        entry("minus.magnifyingglass",              "\u{E71F}", "zoom-out-symbolic", "zoom_out", fluent: 0x0F8C6, filled: 0x0F8DE),
        entry("gear",                               "\u{E713}", "emblem-system-symbolic", "settings", fluent: 0x0F6A9, filled: 0x0F6B2),
        entry("gearshape",                          "\u{E713}", "emblem-system-symbolic", "settings", fluent: 0x0F6A9, filled: 0x0F6B2),
        entry("gearshape.2",                        "\u{E713}", "emblem-system-symbolic", "settings", fluent: 0x0F6A9, filled: 0x0F6B2),
        entry("wrench",                             "\u{E90F}", "preferences-system-symbolic", "build", fluent: 0x0EE86, filled: 0x0EE86),
        entry("wrench.and.screwdriver",             "\u{E90F}", "preferences-system-symbolic", "build", fluent: 0x0EE87, filled: 0x0EE87),
        entry("hammer",                             "\u{E90F}", "preferences-system-symbolic", "build", fluent: 0x0EE86, filled: 0x0EE86),
        entry("slider.horizontal.3",                "\u{E9E9}", "preferences-other-symbolic", "tune", fluent: 0x0F587, filled: 0x0F591),
        entry("sidebar.left",                       "\u{E700}", "sidebar-show-symbolic", "menu", fluent: 0x0E8B0, filled: 0x0E8BE),
        entry("sidebar.leading",                    "\u{E700}", "sidebar-show-symbolic", "menu", fluent: 0x0E8B0, filled: 0x0E8BE),
        entry("line.3.horizontal",                  "\u{E700}", "open-menu-symbolic", "menu", fluent: 0x0F560, filled: 0x0F56A),
        entry("line.3.horizontal.decrease",         "\u{E71C}", "view-filter-symbolic", "filter_list", fluent: 0x0F406, filled: 0x0F405),
        entry("line.3.horizontal.decrease.circle",  "\u{E71C}", "view-filter-symbolic", "filter_list", fluent: 0x0F406, filled: 0x0F405),
        entry("ellipsis",                           "\u{E712}", "view-more-horizontal-symbolic", "more_horiz", fluent: 0x0E824, filled: 0x0E832),
        entry("ellipsis.circle",                    "\u{E712}", "view-more-horizontal-symbolic", "more_horiz", fluent: 0x0E821, filled: 0x0E82F),
        entry("chevron.left",                       "\u{E76B}", "go-previous-symbolic", "chevron_left", fluent: 0x0F2AA, filled: 0x0F2AA),
        entry("chevron.right",                      "\u{E76C}", "go-next-symbolic", "chevron_right", fluent: 0x0F2B0, filled: 0x0F2B0),
        entry("chevron.up",                         "\u{E70E}", "go-up-symbolic", "expand_less", fluent: 0x0F2B6, filled: 0x0F2B6),
        entry("chevron.down",                       "\u{E70D}", "go-down-symbolic", "expand_more", fluent: 0x0F2A3, filled: 0x0F2A3),
        entry("arrow.left",                         "\u{E72B}", "go-previous-symbolic", "arrow_back", fluent: 0x0F15B, filled: 0x0F15B),
        entry("arrow.right",                        "\u{E72A}", "go-next-symbolic", "arrow_forward", fluent: 0x0F181, filled: 0x0F181),
        entry("arrow.up",                           "\u{E74A}", "go-up-symbolic", "arrow_upward", fluent: 0x0F19B, filled: 0x0F19B),
        entry("arrow.down",                         "\u{E74B}", "go-down-symbolic", "arrow_downward", fluent: 0x0F148, filled: 0x0F148),
        entry("arrow.clockwise",                    "\u{E72C}", "view-refresh-symbolic", "refresh", fluent: 0x0F13D, filled: 0x0F13D),
        entry("arrow.counterclockwise",             "\u{E7A7}", "edit-undo-symbolic", "undo", fluent: 0x0F13F, filled: 0x0F13F),
        entry("arrow.uturn.backward",               "\u{E7A7}", "edit-undo-symbolic", "undo", fluent: 0x0F199, filled: 0x0F199),
        entry("arrow.uturn.forward",                "\u{E7A6}", "edit-redo-symbolic", "redo", fluent: 0x0F16E, filled: 0x0F16E),
        entry("arrow.up.arrow.down",                "\u{E8CB}", "view-sort-ascending-symbolic", "swap_vert", fluent: 0x0F18A, filled: 0x0F18A),
        entry("arrow.triangle.2.circlepath",        "\u{E895}", "emblem-synchronizing-symbolic", "sync", fluent: 0x0F190, filled: 0x0F190),
        entry("arrow.down.circle",                  "\u{E896}", "folder-download-symbolic", "download", fluent: 0x0F12C, filled: 0x0F12C),
        entry("arrow.down.to.line",                 "\u{E896}", "folder-download-symbolic", "download", fluent: 0x0F150, filled: 0x0F150),
        entry("arrow.up.to.line",                   "\u{E898}", "send-to-symbolic", "upload", fluent: 0x0F1A4, filled: 0x0F1A4),
        entry("arrow.up.right.square",              "\u{E8A7}", "window-new-symbolic", "open_in_new", fluent: 0x0F582, filled: 0x0F58C),
        entry("arrow.up.forward.app",               "\u{E8A7}", "window-new-symbolic", "open_in_new", fluent: 0x0F582, filled: 0x0F58C),
        entry("arrow.up.left.and.arrow.down.right", "\u{E740}", "view-fullscreen-symbolic", "fullscreen", fluent: 0x0E684, filled: 0x0E691),
        entry("arrow.down.right.and.arrow.up.left", "\u{E73F}", "view-restore-symbolic", "fullscreen_exit", fluent: 0x0E687, filled: 0x0E694),
        entry("square.and.arrow.up",                "\u{E72D}", "document-send-symbolic", "share", fluent: 0x0F6B5, filled: 0x0F6BE),
        entry("square.and.arrow.down",              "\u{E896}", "document-save-symbolic", "download", fluent: 0x0F150, filled: 0x0F150),
        entry("trash",                              "\u{E74D}", "user-trash-symbolic", "delete", fluent: 0x0F34C, filled: 0x0F34C),
        entry("pencil",                             "\u{E70F}", "document-edit-symbolic", "edit", fluent: 0x0F3DD, filled: 0x0F3DC),
        entry("square.and.pencil",                  "\u{E70F}", "document-edit-symbolic", "edit", fluent: 0x0F314, filled: 0x0F314),
        entry("doc.on.doc",                         "\u{E8C8}", "edit-copy-symbolic", "content_copy", fluent: 0x0F32B, filled: 0x0F32B),
        entry("doc.on.clipboard",                   "\u{E77F}", "edit-paste-symbolic", "content_paste", fluent: 0x0F2D5, filled: 0x0F2D5),
        entry("scissors",                           "\u{E8C6}", "edit-cut-symbolic", "content_cut", fluent: 0x0F33A, filled: 0x0F33A),
        entry("paperplane",                         "\u{E724}", "mail-send-symbolic", "send", fluent: 0x0F699, filled: 0x0F6A2),
        entry("paperclip",                          "\u{E723}", "mail-attachment-symbolic", "attach_file", fluent: 0x0F1A9, filled: 0x0F1A9),
        entry("link",                               "\u{E71B}", "insert-link-symbolic", "link", fluent: 0x0F4E4, filled: 0x0F4EE),
        entry("printer",                            "\u{E749}", "printer-symbolic", "print", fluent: 0x0F62A, filled: 0x0F634),
        entry("square.and.arrow.down.on.square",    "\u{E74E}", "document-save-symbolic", "save", fluent: 0x0F67F, filled: 0x0F689),
        entry("tray",                               "\u{E7B8}", "mail-inbox-symbolic", "inbox", fluent: 0x0F514, filled: 0x0F51E),
        entry("tray.full",                          "\u{E7B8}", "mail-inbox-symbolic", "inbox", fluent: 0x0F514, filled: 0x0F51E),
        entry("archivebox",                         "\u{E7B8}", "package-x-generic-symbolic", "archive", fluent: 0x0F139, filled: 0x0F139),
        entry("shippingbox",                        "\u{E7B8}", "package-x-generic-symbolic", "inventory_2", fluent: 0x0E1BB, filled: 0x0E1CF),
        entry("tag",                                "\u{E8EC}", "tag-symbolic", "sell", fluent: 0x0F77C, filled: 0x0F794),
        entry("flag",                               "\u{E7C1}", "flag-symbolic", "flag", fluent: 0x0F40B, filled: 0x0F40A),
        entry("pin",                                "\u{E718}", "view-pin-symbolic", "push_pin", fluent: 0x0F601, filled: 0x0F60B),
        entry("pin.slash",                          "\u{E77A}", "view-pin-symbolic", "push_pin", fluent: 0x0F603, filled: 0x0F60D),
        entry("lock",                               "\u{E72E}", "changes-prevent-symbolic", "lock", fluent: 0x0E78F, filled: 0x0E79D),
        entry("lock.open",                          "\u{E785}", "changes-allow-symbolic", "lock_open", fluent: 0x0E795, filled: 0x0E7A3),
        entry("key",                                "\u{E8D7}", "dialog-password-symbolic", "key", fluent: 0x0F4B6, filled: 0x0F4C0),
        entry("eye",                                "\u{E7B3}", "view-reveal-symbolic", "visibility", fluent: 0x0E5F2, filled: 0x0E5FF),
        entry("eye.slash",                          "\u{ED1A}", "view-conceal-symbolic", "visibility_off", fluent: 0x0E5F5, filled: 0x0E602),
        entry("bell",                               "\u{EA8F}", "preferences-system-notifications-symbolic", "notifications", fluent: 0x0F114, filled: 0x0F114),
        entry("bell.slash",                         "\u{E7ED}", "notifications-disabled-symbolic", "notifications_off", fluent: 0x0F118, filled: 0x0F118),
        entry("heart",                              "\u{EB51}", "emblem-favorite-symbolic", "favorite_border", fluent: 0x0F479, filled: 0x0F47D),
        entry("heart.fill",                         "\u{EB52}", "emblem-favorite-symbolic", "favorite", fluent: 0x0F479, filled: 0x0F47D, preferFilled: true),
        entry("star",                               "\u{E734}", "non-starred-symbolic", "star_border", fluent: 0x0F70F, filled: 0x0F718),
        entry("star.fill",                          "\u{E735}", "starred-symbolic", "star", fluent: 0x0F70F, filled: 0x0F718, preferFilled: true),
        entry("hand.thumbsup",                      "\u{E8E1}", "emblem-ok-symbolic", "thumb_up", fluent: 0x0F81F, filled: 0x0F838),
        entry("hand.thumbsdown",                    "\u{E8E0}", "action-unavailable-symbolic", "thumb_down", fluent: 0x0F81D, filled: 0x0F836),
        entry("bubble.left",                        "\u{E8BD}", "chat-message-new-symbolic", "chat_bubble_outline", fluent: 0x0F286, filled: 0x0F286),
        entry("message",                            "\u{E8BD}", "chat-message-new-symbolic", "chat_bubble_outline", fluent: 0x0F286, filled: 0x0F286),
        entry("bubble.left.and.bubble.right",       "\u{E8F2}", "chat-symbolic", "forum", fluent: 0x0F8C8, filled: 0x0F8E0),
        entry("envelope",                           "\u{E715}", "mail-unread-symbolic", "mail", fluent: 0x0F506, filled: 0x0F510),
        entry("envelope.open",                      "\u{E8C3}", "mail-read-symbolic", "drafts", fluent: 0x0F521, filled: 0x0F52B),
        entry("phone",                              "\u{E717}", "call-start-symbolic", "call", fluent: 0x0E270, filled: 0x0E284),
        entry("video",                              "\u{E714}", "camera-video-symbolic", "videocam", fluent: 0x0F84C, filled: 0x0F864),
        entry("camera",                             "\u{E722}", "camera-photo-symbolic", "photo_camera", fluent: 0x0F254, filled: 0x0F254),
        entry("mic",                                "\u{E720}", "audio-input-microphone-symbolic", "mic", fluent: 0x0E7F9, filled: 0x0E807),
        entry("mic.slash",                          "\u{EC54}", "microphone-disabled-symbolic", "mic_off", fluent: 0x0E7FE, filled: 0x0E80C),
        entry("speaker.wave.2",                     "\u{E767}", "audio-volume-high-symbolic", "volume_up", fluent: 0x0EB42, filled: 0x0EB4B),
        entry("speaker.slash",                      "\u{E74F}", "audio-volume-muted-symbolic", "volume_off", fluent: 0x0EB4A, filled: 0x0EB53),
        entry("speaker",                            "\u{E7F5}", "audio-speakers-symbolic", "speaker", fluent: 0x0EB38, filled: 0x0EB41),
        entry("headphones",                         "\u{E7F6}", "audio-headphones-symbolic", "headphones", fluent: 0x0E6EE, filled: 0x0E6FB),
        entry("play",                               "\u{E768}", "media-playback-start-symbolic", "play_arrow", fluent: 0x0F605, filled: 0x0F60F),
        entry("pause",                              "\u{E769}", "media-playback-pause-symbolic", "pause", fluent: 0x0F5A1, filled: 0x0F5AB),
        entry("stop",                               "\u{E71A}", "media-playback-stop-symbolic", "stop", fluent: 0x0F72A, filled: 0x0F742),
        entry("forward.end",                        "\u{E893}", "media-skip-forward-symbolic", "skip_next", fluent: 0x0F569, filled: 0x0F573),
        entry("backward.end",                       "\u{E892}", "media-skip-backward-symbolic", "skip_previous", fluent: 0x0F628, filled: 0x0F632),
        entry("shuffle",                            "\u{E8B1}", "media-playlist-shuffle-symbolic", "shuffle", fluent: 0x0EF36, filled: 0x0EF36),
        entry("repeat",                             "\u{E8EE}", "media-playlist-repeat-symbolic", "repeat", fluent: 0x0F171, filled: 0x0F171),
        entry("music.note",                         "\u{E8D6}", "audio-x-generic-symbolic", "music_note", fluent: 0x0E854, filled: 0x0E862),
        entry("photo",                              "\u{E91B}", "image-x-generic-symbolic", "image", fluent: 0x0F488, filled: 0x0F48F),
        entry("photo.on.rectangle",                 "\u{E91B}", "image-x-generic-symbolic", "photo_library", fluent: 0x0E725, filled: 0x0E732),
        entry("film",                               "\u{E8B2}", "video-x-generic-symbolic", "movie", fluent: 0x0EEFB, filled: 0x0EEFB),
        entry("tv",                                 "\u{E7F4}", "video-display-symbolic", "tv", fluent: 0x0EDC2, filled: 0x0EDC2),
        entry("display",                            "\u{E7F4}", "video-display-symbolic", "desktop_windows", fluent: 0x0F359, filled: 0x0F359),
        entry("desktopcomputer",                    "\u{E7F4}", "computer-symbolic", "desktop_windows", fluent: 0x0F359, filled: 0x0F359),
        entry("laptopcomputer",                     "\u{E7F8}", "computer-symbolic", "laptop", fluent: 0x0F4C3, filled: 0x0F4CD),
        entry("iphone",                             "\u{E8EA}", "phone-symbolic", "smartphone", fluent: 0x0F5E0, filled: 0x0F5EA),
        entry("keyboard",                           "\u{E765}", "input-keyboard-symbolic", "keyboard", fluent: 0x0F4B8, filled: 0x0F4C2),
        entry("gamecontroller",                     "\u{E7FC}", "input-gaming-symbolic", "sports_esports", fluent: 0x0E68A, filled: 0x0E697),
        entry("person",                             "\u{E77B}", "avatar-default-symbolic", "person", fluent: 0x0F5BD, filled: 0x0F5C7),
        entry("person.circle",                      "\u{E77B}", "avatar-default-symbolic", "account_circle", fluent: 0x0E928, filled: 0x0E93A),
        entry("person.crop.circle",                 "\u{E77B}", "avatar-default-symbolic", "account_circle", fluent: 0x0E928, filled: 0x0E93A),
        entry("person.2",                           "\u{E716}", "system-users-symbolic", "group", fluent: 0x0F5A8, filled: 0x0F5B2),
        entry("person.badge.plus",                  "\u{E8FA}", "contact-new-symbolic", "person_add", fluent: 0x0F5C2, filled: 0x0F5CC),
        entry("house",                              "\u{E80F}", "go-home-symbolic", "home", fluent: 0x0F480, filled: 0x0F487),
        entry("globe",                              "\u{E774}", "web-browser-symbolic", "language", fluent: 0x0F45A, filled: 0x0F45E),
        entry("mappin",                             "\u{E707}", "mark-location-symbolic", "place", fluent: 0x0F4F8, filled: 0x0F502),
        entry("mappin.and.ellipse",                 "\u{E707}", "mark-location-symbolic", "place", fluent: 0x0F4F8, filled: 0x0F502),
        entry("location",                           "\u{E81D}", "find-location-symbolic", "near_me", fluent: 0xF0065, filled: 0xF0069),
        entry("car",                                "\u{E804}", "car-symbolic", "directions_car", fluent: 0x0F848, filled: 0x0F860),
        entry("airplane",                           "\u{E709}", "airplane-mode-symbolic", "flight", fluent: 0x0F10F, filled: 0x0F10F),
        entry("calendar",                           "\u{E787}", "x-office-calendar-symbolic", "calendar_today", fluent: 0x0E24E, filled: 0x0E262),
        entry("clock",                              "\u{E823}", "preferences-system-time-symbolic", "schedule", fluent: 0x0F2DD, filled: 0x0F2DD),
        entry("clock.arrow.circlepath",             "\u{E81C}", "document-open-recent-symbolic", "history", fluent: 0x0F47E, filled: 0x0F485),
        entry("timer",                              "\u{E916}", "timer-symbolic", "timer", fluent: 0x0ED88, filled: 0x0ED88),
        entry("stopwatch",                          "\u{E916}", "timer-symbolic", "timer", fluent: 0x0ED88, filled: 0x0ED88),
        entry("alarm",                              "\u{EA8F}", "alarm-symbolic", "alarm", fluent: 0x0F2E1, filled: 0x0F2E1),
        entry("cart",                               "\u{E7BF}", "shopping-cart-symbolic", "shopping_cart", fluent: 0x0E2AC, filled: 0x0E2C0),
        entry("bag",                                "\u{E719}", "shopping-bag-symbolic", "shopping_bag", fluent: 0x0F76F, filled: 0x0F787),
        entry("creditcard",                         "\u{E8C7}", "credit-card-symbolic", "credit_card", fluent: 0x0F5A4, filled: 0x0F5AE),
        entry("book",                               "\u{E82D}", "accessories-dictionary-symbolic", "menu_book", fluent: 0x0F8FD, filled: 0x0E172),
        entry("books.vertical",                     "\u{E8F1}", "accessories-dictionary-symbolic", "library_books", fluent: 0x0E762, filled: 0x0E770),
        entry("doc",                                "\u{E8A5}", "text-x-generic-symbolic", "description", fluent: 0x0F378, filled: 0x0F378),
        entry("doc.text",                           "\u{E8A5}", "text-x-generic-symbolic", "description", fluent: 0x0E557, filled: 0x0E563),
        entry("note.text",                          "\u{E70B}", "accessories-text-editor-symbolic", "sticky_note_2", fluent: 0x0F56B, filled: 0x0F575),
        entry("folder",                             "\u{E8B7}", "folder-symbolic", "folder", fluent: 0x0F418, filled: 0x0F41C),
        entry("folder.badge.plus",                  "\u{E8F4}", "folder-new-symbolic", "create_new_folder", fluent: 0x0F41C, filled: 0x0F420),
        entry("externaldrive",                      "\u{EDA2}", "drive-harddisk-symbolic", "storage", fluent: 0x0E6E3, filled: 0x0E6F0),
        entry("cloud",                              "\u{E753}", "weather-overcast-symbolic", "cloud", fluent: 0x0F2E4, filled: 0x0F2E4),
        entry("icloud",                             "\u{E753}", "weather-overcast-symbolic", "cloud", fluent: 0x0F2E4, filled: 0x0F2E4),
        entry("sun.max",                            "\u{E706}", "weather-clear-symbolic", "light_mode", fluent: 0x0F8A1, filled: 0x0F8B9),
        entry("moon",                               "\u{E708}", "weather-clear-night-symbolic", "dark_mode", fluent: 0x0F87D, filled: 0x0F895),
        entry("bolt",                               "\u{E945}", "thunderbolt-symbolic", "bolt", fluent: 0x0E618, filled: 0x0E625),
        entry("wifi",                               "\u{E701}", "network-wireless-symbolic", "wifi", fluent: 0x0F8AC, filled: 0x0F8C4),
        entry("network",                            "\u{E968}", "network-wired-symbolic", "lan", fluent: 0x0E6B6, filled: 0x0E6C3),
        entry("antenna.radiowaves.left.and.right",  "\u{E704}", "network-cellular-symbolic", "podcasts", fluent: 0x0F271, filled: 0x0F271),
        entry("battery.100",                        "\u{E83F}", "battery-full-symbolic", "battery_full", fluent: 0x0E143, filled: 0x0E14E),
        entry("power",                              "\u{E7E8}", "system-shutdown-symbolic", "power_settings_new", fluent: 0x0F60E, filled: 0x0F618),
        entry("lightbulb",                          "\u{EA80}", "dialog-information-symbolic", "lightbulb", fluent: 0x0F4D6, filled: 0x0F4E0),
        entry("shield",                             "\u{EA18}", "security-high-symbolic", "shield", fluent: 0x0F6BE, filled: 0x0F6C7),
        entry("qrcode",                             "\u{ED14}", "qr-code-symbolic", "qr_code", fluent: 0x0E9EC, filled: 0x0E9F4),
        entry("paintbrush",                         "\u{E790}", "applications-graphics-symbolic", "brush", fluent: 0x0F592, filled: 0x0F59C),
        entry("paintpalette",                       "\u{E790}", "applications-graphics-symbolic", "palette", fluent: 0x0F2F5, filled: 0x0F2F5),
        entry("crop",                               "\u{E7A8}", "edit-cut-symbolic", "crop", fluent: 0x0E42B, filled: 0x0E437),
        entry("rotate.right",                       "\u{E7AD}", "object-rotate-right-symbolic", "rotate_right", fluent: 0x0F185, filled: 0x0F185),
        entry("info.circle",                        "\u{E946}", "dialog-information-symbolic", "info", fluent: 0x0F4A3, filled: 0x0F4AA),
        entry("questionmark.circle",                "\u{E9CE}", "dialog-question-symbolic", "help_outline", fluent: 0x0F63D, filled: 0x0F647),
        entry("exclamationmark.circle",             "\u{E783}", "dialog-error-symbolic", "error_outline", fluent: 0x0F3F1, filled: 0x0F3F0),
        entry("exclamationmark.triangle",           "\u{E7BA}", "dialog-warning-symbolic", "warning", fluent: 0x0F869, filled: 0x0F881),
        entry("checkmark.circle",                   "\u{E930}", "emblem-ok-symbolic", "check_circle", fluent: 0x0F298, filled: 0x0F298),
        entry("xmark.circle",                       "\u{EA39}", "window-close-symbolic", "cancel", fluent: 0x0F36D, filled: 0x0F36D),
        entry("circle",                             "\u{EA3A}", "radio-symbolic", "radio_button_unchecked", fluent: 0x0F2BB, filled: 0x0F2BB),
        entry("circle.fill",                        "\u{EA3B}", "radio-checked-symbolic", "circle", fluent: 0x0F2BB, filled: 0x0F2BB, preferFilled: true),
        entry("square",                             "\u{E739}", "checkbox-symbolic", "check_box_outline_blank", fluent: 0x0F291, filled: 0x0F291),
        entry("checkmark.square",                   "\u{E73A}", "checkbox-checked-symbolic", "check_box", fluent: 0x0F28D, filled: 0x0F28D),
        entry("list.bullet",                        "\u{E8FD}", "view-list-symbolic", "format_list_bulleted", fluent: 0x0ECD9, filled: 0x0ECD7),
        entry("square.grid.2x2",                    "\u{F0E2}", "view-grid-symbolic", "grid_view", fluent: 0x0F462, filled: 0x0F466),
        entry("text.alignleft",                     "\u{E8E4}", "format-justify-left-symbolic", "format_align_left", fluent: 0x0F79F, filled: 0x0F7B7),
        entry("textformat",                         "\u{E8D2}", "format-text-symbolic", "text_fields", fluent: 0x0F7E4, filled: 0x0F7FC),
        entry("textformat.size",                    "\u{E8E9}", "format-text-symbolic", "format_size", fluent: 0x0F7E6, filled: 0x0F7FE),
        entry("bold",                               "\u{E8DD}", "format-text-bold-symbolic", "format_bold", fluent: 0x0F7A4, filled: 0x0F7BC),
        entry("italic",                             "\u{E8DB}", "format-text-italic-symbolic", "format_italic", fluent: 0x0F7F4, filled: 0x0F80C),
        entry("underline",                          "\u{E8DC}", "format-text-underline-symbolic", "format_underlined", fluent: 0x0F80A, filled: 0x0F823),
        entry("delete.left",                        "\u{E750}", "edit-clear-symbolic", "backspace", fluent: 0x0F1B1, filled: 0x0F1B1),
        entry("chart.bar",                          "\u{E9F9}", "utilities-system-monitor-symbolic", "bar_chart", fluent: 0x0F33F, filled: 0x0F33F),
        entry("chart.pie",                          "\u{EB05}", "utilities-system-monitor-symbolic", "pie_chart", fluent: 0x0F344, filled: 0x0F344),
        entry("chart.line.uptrend.xyaxis",          "\u{E9D2}", "utilities-system-monitor-symbolic", "show_chart", fluent: 0x0E45D, filled: 0x0E469),
        entry("sparkles",                           "\u{F4A5}", "starred-symbolic", "auto_awesome", fluent: 0x0EB33, filled: 0x0EB3C),
        entry("cube",                               "\u{F158}", "package-x-generic-symbolic", "view_in_ar", fluent: 0x0F335, filled: 0x0F335),
        entry("flame",                              "\u{ECAD}", "weather-severe-alert-symbolic", "local_fire_department", fluent: 0x0EF69, filled: 0x0EF69),
        entry("building.columns",                   "\u{EC08}", "bank-symbolic", "account_balance", fluent: 0x0E20D, filled: 0x0E221),
        entry("square.stack.3d.up",                 "\u{E81E}", "view-paged-symbolic", "layers", fluent: 0x0F4CB, filled: 0x0F4D5),
        entry("checklist",                          "\u{E9D5}", "view-list-bullet-symbolic", "checklist", fluent: 0x0EC92, filled: 0x0EC90),
        entry("list.clipboard",                     "\u{F0E3}", "edit-paste-symbolic", "assignment", fluent: 0x0E361, filled: 0x0E376),
        entry("bookmark",                           nil       , "user-bookmarks-symbolic", "bookmark_border", fluent: 0x0F1F5, filled: 0x0F1F5),
        entry("bookmark.fill",                      nil       , "user-bookmarks-symbolic", "bookmark", fluent: 0x0F1F5, filled: 0x0F1F5, preferFilled: true),
        entry("map",                                nil       , "map-symbolic", "map", fluent: 0x0E7DA, filled: 0x0E7E8),
        entry("fork.knife",                         "\u{ED56}", "restaurant-symbolic", "restaurant", fluent: 0x0F443, filled: 0x0F447),
        entry("cup.and.saucer",                     "\u{EC32}", "cafe-symbolic", "local_cafe", fluent: 0x0F3C4, filled: 0x0F3C4),
        entry("birthday.cake",                      nil       , "cake-symbolic", "cake", fluent: 0x0E66B, filled: 0x0E678),
        entry("wifi.slash",                         "\u{F384}", "network-wireless-offline-symbolic", "wifi_off", fluent: 0x0EE59, filled: 0x0EE59),
        entry("briefcase",                          "\u{E821}", "applications-office-symbolic", "work", fluent: 0x0F1FC, filled: 0x0F1FC),
        entry("graduationcap",                      "\u{E7BE}", "applications-science-symbolic", "school", fluent: 0x0E6E6, filled: 0x0E6F3),
        entry("stethoscope",                        "\u{E95E}", "heart-symbolic", "medical_services", fluent: 0x0F724, filled: 0x0F73C),
        entry("megaphone",                          "\u{E789}", "audio-volume-high-symbolic", "campaign", fluent: 0x0F537, filled: 0x0F541),
        entry("hand.raised",                        nil       , "action-unavailable-symbolic", "front_hand", fluent: 0x0E6DB, filled: 0x0E6E8),
        entry("gift",                               "\u{E7BF}", "package-x-generic-symbolic", "card_giftcard", fluent: 0x0F455, filled: 0x0F459),
        entry("trophy",                             "\u{E734}", "starred-symbolic", "emoji_events", fluent: 0x0F836, filled: 0x0F84E),
        entry("leaf",                               nil       , "weather-clear-symbolic", "eco", fluent: 0x0F4D1, filled: 0x0F4DB),
        entry("drop",                               nil       , "weather-showers-symbolic", "water_drop", fluent: 0x0E590, filled: 0x0E59C),
        entry("snowflake",                          nil       , "weather-snow-symbolic", "ac_unit", fluent: 0x0F89B, filled: 0x0F8B3),
        entry("umbrella",                           nil       , "weather-showers-symbolic", "umbrella", fluent: 0x0EDCC, filled: 0x0EDCC),
        entry("bed.double",                         nil       , "night-light-symbolic", "bed", fluent: 0x0F1D9, filled: 0x0F1D9),
        entry("figure.walk",                        "\u{E805}", "avatar-default-symbolic", "directions_walk", fluent: 0x0F087, filled: 0x0F087),
        entry("figure.run",                         "\u{E805}", "avatar-default-symbolic", "directions_run", fluent: 0x0EEDC, filled: 0x0EEDC),
        entry("bicycle",                            nil       , "bicycle-symbolic", "directions_bike", fluent: 0x0EDD2, filled: 0x0EDD2),
        entry("bus",                                "\u{EB47}", "bus-symbolic", "directions_bus", fluent: 0x0EDD4, filled: 0x0EDD4),
        entry("tram",                               "\u{EB4D}", "train-symbolic", "directions_transit", fluent: 0x0EDE6, filled: 0x0EDE6),
        entry("ferry",                              "\u{EB48}", "ferry-symbolic", "directions_boat", fluent: 0x0EDE3, filled: 0x0EDE3),
        entry("fuelpump",                           nil       , "gas-station-symbolic", "local_gas_station", fluent: 0x0E690, filled: 0x0E69D),
        entry("cpu",                                "\u{E950}", "computer-symbolic", "memory", fluent: 0x0E4AC, filled: 0x0E4B8),
        entry("terminal",                           "\u{E756}", "utilities-terminal-symbolic", "terminal", fluent: 0x0EE6F, filled: 0x0EE6F),
        entry("chevron.left.forwardslash.chevron.right", "\u{E943}", "text-x-script-symbolic", "code", fluent: 0x0F2EF, filled: 0x0F2EF),
        entry("barcode",                            "\u{EC5A}", "qr-code-symbolic", "qr_code_scanner", fluent: 0x0F1BA, filled: 0x0F1BA),
        entry("banknote",                           "\u{E8C7}", "credit-card-symbolic", "payments", fluent: 0x0F54F, filled: 0x0F559),
        entry("hourglass",                          nil       , "preferences-system-time-symbolic", "hourglass_empty", fluent: 0x0EF6B, filled: 0x0EF6B),
        entry("wand.and.stars",                     nil       , "applications-graphics-symbolic", "auto_fix_high", fluent: 0x0EE37, filled: 0x0EE37),
        entry("eyedropper",                         nil       , "color-select-symbolic", "colorize", fluent: 0x0E5FD, filled: 0x0E60A),
        entry("ruler",                              nil       , "accessories-calculator-symbolic", "straighten", fluent: 0x0F67C, filled: 0x0F686),
        entry("signature",                          nil       , "document-edit-symbolic", "draw", fluent: 0x0F6DC, filled: 0x0F6E5),
        entry("text.quote",                         nil       , "format-indent-more-symbolic", "format_quote", fluent: 0x0F800, filled: 0x0F819),
        entry("list.number",                        "\u{E8FD}", "view-list-ordered-symbolic", "format_list_numbered", fluent: 0x0F7F9, filled: 0x0F812),
        entry("tablecells",                         "\u{F0E2}", "view-grid-symbolic", "table_chart", fluent: 0x0F75D, filled: 0x0F775),
        entry("macwindow",                          "\u{E737}", "window-new-symbolic", "web_asset", fluent: 0x0F8B5, filled: 0x0F8CD),
        entry("video.slash",                        "\u{EA14}", "camera-disabled-symbolic", "videocam_off", fluent: 0x0F851, filled: 0x0F869),
        entry("phone.down",                         "\u{E778}", "call-stop-symbolic", "call_end", fluent: 0x0F247, filled: 0x0F247),
        entry("icloud.and.arrow.down",              "\u{EBD3}", "folder-download-symbolic", "cloud_download", fluent: 0x0E38D, filled: 0x0E3A2),
        entry("icloud.and.arrow.up",                "\u{EC8E}", "send-to-symbolic", "cloud_upload", fluent: 0x0E393, filled: 0x0E3A8),
        entry("checkmark.shield",                   "\u{EA18}", "security-high-symbolic", "verified_user", fluent: 0x0EAC8, filled: 0x0EAD1),
        entry("cloud.rain",                         "\u{E753}", "weather-showers-symbolic", "umbrella", fluent: 0x0F886, filled: 0x0F89E),
        entry("cloud.sun",                          "\u{E706}", "weather-few-clouds-symbolic", "wb_cloudy", fluent: 0x0F880, filled: 0x0F898),
        entry("thermometer.medium",                 "\u{E9CA}", "sensors-temperature-symbolic", "thermostat", fluent: 0x0F78F, filled: 0x0F7A7),
        entry("pawprint",                           nil       , "face-smile-symbolic", "pets", fluent: 0x0F120, filled: 0x0F120),
        entry("cross.case",                         "\u{E95E}", "help-about-symbolic", "medical_services", fluent: 0x0F1EF, filled: 0x0F1EF),
        entry("pills",                              nil       , "help-about-symbolic", "medication", fluent: 0x0F6F1, filled: 0x0F6FA),
        entry("waveform.path.ecg",                  "\u{E95E}", "utilities-system-monitor-symbolic", "monitor_heart", fluent: 0x0E701, filled: 0x0E70E),
        entry("person.crop.rectangle",              "\u{E77B}", "x-office-address-book-symbolic", "badge", fluent: 0x0F31F, filled: 0x0F31F),
        entry("doc.badge.plus",                     "\u{E7C3}", "document-new-symbolic", "note_add", fluent: 0x0E4DB, filled: 0x0E4E7),
        entry("arrow.down.doc",                     "\u{E896}", "document-save-symbolic", "file_download", fluent: 0x0E4E0, filled: 0x0E4EC),
        entry("arrow.up.doc",                       "\u{E898}", "document-send-symbolic", "file_upload", fluent: 0x0E4E8, filled: 0x0E4F4),
        entry("building.2",                         "\u{E80F}", "go-home-symbolic", "apartment", fluent: 0x0E20B, filled: 0x0E21F),
        entry("sidebar.right",                      "\u{E8A0}", "sidebar-show-right-symbolic", "view_sidebar", fluent: 0x0E8BD, filled: 0x0E8CF),
        entry("rectangle.split.2x1",                "\u{E89F}", "view-dual-symbolic", "view_column", fluent: 0xF0499, filled: 0xF04CD),
    ])
}
