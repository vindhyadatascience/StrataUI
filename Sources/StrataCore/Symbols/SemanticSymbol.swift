/// Cross-platform semantic icon mapping bridging Apple SF Symbols,
/// Windows Segoe Fluent Icons (WinUI 3 `FontIcon`), Linux Freedesktop / GNOME
/// symbolic icon names (GTK4 / libadwaita `GtkImage`), and Android Material Symbols
/// (Jetpack Compose `Icons.Rounded.*`).
public struct SemanticSymbol: Equatable, Hashable, Sendable {
    public let sfSymbol: String
    public let fluentGlyph: String
    public let freedesktopIconName: String
    public let materialIconName: String

    public init(
        sfSymbol: String,
        fluentGlyph: String,
        freedesktopIconName: String,
        materialIconName: String
    ) {
        self.sfSymbol = sfSymbol
        self.fluentGlyph = fluentGlyph
        self.freedesktopIconName = freedesktopIconName
        self.materialIconName = materialIconName
    }

    /// Looks up a symbol by SF Symbol name. Variants without an entry of their own resolve to
    /// their base symbol: `.fill` is ignored and trailing qualifiers are dropped one at a time
    /// (`trash.fill` → `trash`, `plus.circle.fill` → `plus`, `bell.badge` → `bell`), keeping the
    /// requested name in `sfSymbol`. Unknown names degrade to a neutral placeholder glyph/icon.
    public static func lookup(_ systemName: String) -> SemanticSymbol {
        if let exact = table[systemName] { return exact }
        let parts = systemName.split(separator: ".").map(String.init)
        let unfilled = parts.filter { $0 != "fill" }
        for candidate in [parts, unfilled] where !candidate.isEmpty {
            var components = candidate
            while !components.isEmpty {
                if let base = table[components.joined(separator: ".")] {
                    return SemanticSymbol(
                        sfSymbol: systemName,
                        fluentGlyph: base.fluentGlyph,
                        freedesktopIconName: base.freedesktopIconName,
                        materialIconName: base.materialIconName
                    )
                }
                components.removeLast()
            }
        }
        return SemanticSymbol(
            sfSymbol: systemName,
            fluentGlyph: "\u{E946}",
            freedesktopIconName: "image-missing-symbolic",
            materialIconName: "help_outline"
        )
    }

    private static func entry(_ name: String, _ glyph: String, _ freedesktop: String, _ material: String) -> (String, SemanticSymbol) {
        (name, SemanticSymbol(sfSymbol: name, fluentGlyph: glyph, freedesktopIconName: freedesktop, materialIconName: material))
    }

    /// Common SF Symbols. Each Fluent glyph was checked by rendering it from Segoe Fluent Icons;
    /// symbols without a faithful Fluent counterpart (e.g. `bookmark`, `map`) are left out.
    public static let table: [String: SemanticSymbol] = Dictionary(uniqueKeysWithValues: [
        entry("plus",                               "\u{E710}", "list-add-symbolic", "add"),
        entry("minus",                              "\u{E738}", "list-remove-symbolic", "remove"),
        entry("xmark",                              "\u{E711}", "window-close-symbolic", "close"),
        entry("checkmark",                          "\u{E73E}", "object-select-symbolic", "check"),
        entry("magnifyingglass",                    "\u{E721}", "system-search-symbolic", "search"),
        entry("plus.magnifyingglass",               "\u{E8A3}", "zoom-in-symbolic", "zoom_in"),
        entry("minus.magnifyingglass",              "\u{E71F}", "zoom-out-symbolic", "zoom_out"),
        entry("gear",                               "\u{E713}", "emblem-system-symbolic", "settings"),
        entry("gearshape",                          "\u{E713}", "emblem-system-symbolic", "settings"),
        entry("gearshape.2",                        "\u{E713}", "emblem-system-symbolic", "settings"),
        entry("wrench",                             "\u{E90F}", "preferences-system-symbolic", "build"),
        entry("wrench.and.screwdriver",             "\u{E90F}", "preferences-system-symbolic", "build"),
        entry("hammer",                             "\u{E90F}", "preferences-system-symbolic", "build"),
        entry("slider.horizontal.3",                "\u{E9E9}", "preferences-other-symbolic", "tune"),
        entry("sidebar.left",                       "\u{E700}", "sidebar-show-symbolic", "menu"),
        entry("sidebar.leading",                    "\u{E700}", "sidebar-show-symbolic", "menu"),
        entry("line.3.horizontal",                  "\u{E700}", "open-menu-symbolic", "menu"),
        entry("line.3.horizontal.decrease",         "\u{E71C}", "view-filter-symbolic", "filter_list"),
        entry("line.3.horizontal.decrease.circle",  "\u{E71C}", "view-filter-symbolic", "filter_list"),
        entry("ellipsis",                           "\u{E712}", "view-more-horizontal-symbolic", "more_horiz"),
        entry("ellipsis.circle",                    "\u{E712}", "view-more-horizontal-symbolic", "more_horiz"),
        entry("chevron.left",                       "\u{E76B}", "go-previous-symbolic", "chevron_left"),
        entry("chevron.right",                      "\u{E76C}", "go-next-symbolic", "chevron_right"),
        entry("chevron.up",                         "\u{E70E}", "go-up-symbolic", "expand_less"),
        entry("chevron.down",                       "\u{E70D}", "go-down-symbolic", "expand_more"),
        entry("arrow.left",                         "\u{E72B}", "go-previous-symbolic", "arrow_back"),
        entry("arrow.right",                        "\u{E72A}", "go-next-symbolic", "arrow_forward"),
        entry("arrow.up",                           "\u{E74A}", "go-up-symbolic", "arrow_upward"),
        entry("arrow.down",                         "\u{E74B}", "go-down-symbolic", "arrow_downward"),
        entry("arrow.clockwise",                    "\u{E72C}", "view-refresh-symbolic", "refresh"),
        entry("arrow.counterclockwise",             "\u{E7A7}", "edit-undo-symbolic", "undo"),
        entry("arrow.uturn.backward",               "\u{E7A7}", "edit-undo-symbolic", "undo"),
        entry("arrow.uturn.forward",                "\u{E7A6}", "edit-redo-symbolic", "redo"),
        entry("arrow.up.arrow.down",                "\u{E8CB}", "view-sort-ascending-symbolic", "swap_vert"),
        entry("arrow.triangle.2.circlepath",        "\u{E895}", "emblem-synchronizing-symbolic", "sync"),
        entry("arrow.down.circle",                  "\u{E896}", "folder-download-symbolic", "download"),
        entry("arrow.down.to.line",                 "\u{E896}", "folder-download-symbolic", "download"),
        entry("arrow.up.to.line",                   "\u{E898}", "send-to-symbolic", "upload"),
        entry("arrow.up.right.square",              "\u{E8A7}", "window-new-symbolic", "open_in_new"),
        entry("arrow.up.forward.app",               "\u{E8A7}", "window-new-symbolic", "open_in_new"),
        entry("arrow.up.left.and.arrow.down.right", "\u{E740}", "view-fullscreen-symbolic", "fullscreen"),
        entry("arrow.down.right.and.arrow.up.left", "\u{E73F}", "view-restore-symbolic", "fullscreen_exit"),
        entry("square.and.arrow.up",                "\u{E72D}", "document-send-symbolic", "share"),
        entry("square.and.arrow.down",              "\u{E896}", "document-save-symbolic", "download"),
        entry("trash",                              "\u{E74D}", "user-trash-symbolic", "delete"),
        entry("pencil",                             "\u{E70F}", "document-edit-symbolic", "edit"),
        entry("square.and.pencil",                  "\u{E70F}", "document-edit-symbolic", "edit"),
        entry("doc.on.doc",                         "\u{E8C8}", "edit-copy-symbolic", "content_copy"),
        entry("doc.on.clipboard",                   "\u{E77F}", "edit-paste-symbolic", "content_paste"),
        entry("scissors",                           "\u{E8C6}", "edit-cut-symbolic", "content_cut"),
        entry("paperplane",                         "\u{E724}", "mail-send-symbolic", "send"),
        entry("paperclip",                          "\u{E723}", "mail-attachment-symbolic", "attach_file"),
        entry("link",                               "\u{E71B}", "insert-link-symbolic", "link"),
        entry("printer",                            "\u{E749}", "printer-symbolic", "print"),
        entry("square.and.arrow.down.on.square",    "\u{E74E}", "document-save-symbolic", "save"),
        entry("tray",                               "\u{E7B8}", "mail-inbox-symbolic", "inbox"),
        entry("tray.full",                          "\u{E7B8}", "mail-inbox-symbolic", "inbox"),
        entry("archivebox",                         "\u{E7B8}", "package-x-generic-symbolic", "archive"),
        entry("shippingbox",                        "\u{E7B8}", "package-x-generic-symbolic", "inventory_2"),
        entry("tag",                                "\u{E8EC}", "tag-symbolic", "sell"),
        entry("flag",                               "\u{E7C1}", "flag-symbolic", "flag"),
        entry("pin",                                "\u{E718}", "view-pin-symbolic", "push_pin"),
        entry("pin.slash",                          "\u{E77A}", "view-pin-symbolic", "push_pin"),
        entry("lock",                               "\u{E72E}", "changes-prevent-symbolic", "lock"),
        entry("lock.open",                          "\u{E785}", "changes-allow-symbolic", "lock_open"),
        entry("key",                                "\u{E8D7}", "dialog-password-symbolic", "key"),
        entry("eye",                                "\u{E7B3}", "view-reveal-symbolic", "visibility"),
        entry("eye.slash",                          "\u{ED1A}", "view-conceal-symbolic", "visibility_off"),
        entry("bell",                               "\u{EA8F}", "preferences-system-notifications-symbolic", "notifications"),
        entry("bell.slash",                         "\u{E7ED}", "notifications-disabled-symbolic", "notifications_off"),
        entry("heart",                              "\u{EB51}", "emblem-favorite-symbolic", "favorite_border"),
        entry("heart.fill",                         "\u{EB52}", "emblem-favorite-symbolic", "favorite"),
        entry("star",                               "\u{E734}", "non-starred-symbolic", "star_border"),
        entry("star.fill",                          "\u{E735}", "starred-symbolic", "star"),
        entry("hand.thumbsup",                      "\u{E8E1}", "emblem-ok-symbolic", "thumb_up"),
        entry("hand.thumbsdown",                    "\u{E8E0}", "action-unavailable-symbolic", "thumb_down"),
        entry("bubble.left",                        "\u{E8BD}", "chat-message-new-symbolic", "chat_bubble_outline"),
        entry("message",                            "\u{E8BD}", "chat-message-new-symbolic", "chat_bubble_outline"),
        entry("bubble.left.and.bubble.right",       "\u{E8F2}", "chat-symbolic", "forum"),
        entry("envelope",                           "\u{E715}", "mail-unread-symbolic", "mail"),
        entry("envelope.open",                      "\u{E8C3}", "mail-read-symbolic", "drafts"),
        entry("phone",                              "\u{E717}", "call-start-symbolic", "call"),
        entry("video",                              "\u{E714}", "camera-video-symbolic", "videocam"),
        entry("camera",                             "\u{E722}", "camera-photo-symbolic", "photo_camera"),
        entry("mic",                                "\u{E720}", "audio-input-microphone-symbolic", "mic"),
        entry("mic.slash",                          "\u{EC54}", "microphone-disabled-symbolic", "mic_off"),
        entry("speaker.wave.2",                     "\u{E767}", "audio-volume-high-symbolic", "volume_up"),
        entry("speaker.slash",                      "\u{E74F}", "audio-volume-muted-symbolic", "volume_off"),
        entry("speaker",                            "\u{E7F5}", "audio-speakers-symbolic", "speaker"),
        entry("headphones",                         "\u{E7F6}", "audio-headphones-symbolic", "headphones"),
        entry("play",                               "\u{E768}", "media-playback-start-symbolic", "play_arrow"),
        entry("pause",                              "\u{E769}", "media-playback-pause-symbolic", "pause"),
        entry("stop",                               "\u{E71A}", "media-playback-stop-symbolic", "stop"),
        entry("forward.end",                        "\u{E893}", "media-skip-forward-symbolic", "skip_next"),
        entry("backward.end",                       "\u{E892}", "media-skip-backward-symbolic", "skip_previous"),
        entry("shuffle",                            "\u{E8B1}", "media-playlist-shuffle-symbolic", "shuffle"),
        entry("repeat",                             "\u{E8EE}", "media-playlist-repeat-symbolic", "repeat"),
        entry("music.note",                         "\u{E8D6}", "audio-x-generic-symbolic", "music_note"),
        entry("photo",                              "\u{E91B}", "image-x-generic-symbolic", "image"),
        entry("photo.on.rectangle",                 "\u{E91B}", "image-x-generic-symbolic", "photo_library"),
        entry("film",                               "\u{E8B2}", "video-x-generic-symbolic", "movie"),
        entry("tv",                                 "\u{E7F4}", "video-display-symbolic", "tv"),
        entry("display",                            "\u{E7F4}", "video-display-symbolic", "desktop_windows"),
        entry("desktopcomputer",                    "\u{E7F4}", "computer-symbolic", "desktop_windows"),
        entry("laptopcomputer",                     "\u{E7F8}", "computer-symbolic", "laptop"),
        entry("iphone",                             "\u{E8EA}", "phone-symbolic", "smartphone"),
        entry("keyboard",                           "\u{E765}", "input-keyboard-symbolic", "keyboard"),
        entry("gamecontroller",                     "\u{E7FC}", "input-gaming-symbolic", "sports_esports"),
        entry("person",                             "\u{E77B}", "avatar-default-symbolic", "person"),
        entry("person.circle",                      "\u{E77B}", "avatar-default-symbolic", "account_circle"),
        entry("person.crop.circle",                 "\u{E77B}", "avatar-default-symbolic", "account_circle"),
        entry("person.2",                           "\u{E716}", "system-users-symbolic", "group"),
        entry("person.badge.plus",                  "\u{E8FA}", "contact-new-symbolic", "person_add"),
        entry("house",                              "\u{E80F}", "go-home-symbolic", "home"),
        entry("globe",                              "\u{E774}", "web-browser-symbolic", "language"),
        entry("mappin",                             "\u{E707}", "mark-location-symbolic", "place"),
        entry("mappin.and.ellipse",                 "\u{E707}", "mark-location-symbolic", "place"),
        entry("location",                           "\u{E81D}", "find-location-symbolic", "near_me"),
        entry("car",                                "\u{E804}", "car-symbolic", "directions_car"),
        entry("airplane",                           "\u{E709}", "airplane-mode-symbolic", "flight"),
        entry("calendar",                           "\u{E787}", "x-office-calendar-symbolic", "calendar_today"),
        entry("clock",                              "\u{E823}", "preferences-system-time-symbolic", "schedule"),
        entry("clock.arrow.circlepath",             "\u{E81C}", "document-open-recent-symbolic", "history"),
        entry("timer",                              "\u{E916}", "timer-symbolic", "timer"),
        entry("stopwatch",                          "\u{E916}", "timer-symbolic", "timer"),
        entry("alarm",                              "\u{EA8F}", "alarm-symbolic", "alarm"),
        entry("cart",                               "\u{E7BF}", "shopping-cart-symbolic", "shopping_cart"),
        entry("bag",                                "\u{E719}", "shopping-bag-symbolic", "shopping_bag"),
        entry("creditcard",                         "\u{E8C7}", "credit-card-symbolic", "credit_card"),
        entry("book",                               "\u{E82D}", "accessories-dictionary-symbolic", "menu_book"),
        entry("books.vertical",                     "\u{E8F1}", "accessories-dictionary-symbolic", "library_books"),
        entry("doc",                                "\u{E8A5}", "text-x-generic-symbolic", "description"),
        entry("doc.text",                           "\u{E8A5}", "text-x-generic-symbolic", "description"),
        entry("note.text",                          "\u{E70B}", "accessories-text-editor-symbolic", "sticky_note_2"),
        entry("folder",                             "\u{E8B7}", "folder-symbolic", "folder"),
        entry("folder.badge.plus",                  "\u{E8F4}", "folder-new-symbolic", "create_new_folder"),
        entry("externaldrive",                      "\u{EDA2}", "drive-harddisk-symbolic", "storage"),
        entry("cloud",                              "\u{E753}", "weather-overcast-symbolic", "cloud"),
        entry("icloud",                             "\u{E753}", "weather-overcast-symbolic", "cloud"),
        entry("sun.max",                            "\u{E706}", "weather-clear-symbolic", "light_mode"),
        entry("moon",                               "\u{E708}", "weather-clear-night-symbolic", "dark_mode"),
        entry("bolt",                               "\u{E945}", "thunderbolt-symbolic", "bolt"),
        entry("wifi",                               "\u{E701}", "network-wireless-symbolic", "wifi"),
        entry("network",                            "\u{E968}", "network-wired-symbolic", "lan"),
        entry("antenna.radiowaves.left.and.right",  "\u{E704}", "network-cellular-symbolic", "podcasts"),
        entry("battery.100",                        "\u{E83F}", "battery-full-symbolic", "battery_full"),
        entry("power",                              "\u{E7E8}", "system-shutdown-symbolic", "power_settings_new"),
        entry("lightbulb",                          "\u{EA80}", "dialog-information-symbolic", "lightbulb"),
        entry("shield",                             "\u{EA18}", "security-high-symbolic", "shield"),
        entry("qrcode",                             "\u{ED14}", "qr-code-symbolic", "qr_code"),
        entry("paintbrush",                         "\u{E790}", "applications-graphics-symbolic", "brush"),
        entry("paintpalette",                       "\u{E790}", "applications-graphics-symbolic", "palette"),
        entry("crop",                               "\u{E7A8}", "edit-cut-symbolic", "crop"),
        entry("rotate.right",                       "\u{E7AD}", "object-rotate-right-symbolic", "rotate_right"),
        entry("info.circle",                        "\u{E946}", "dialog-information-symbolic", "info"),
        entry("questionmark.circle",                "\u{E9CE}", "dialog-question-symbolic", "help_outline"),
        entry("exclamationmark.circle",             "\u{E783}", "dialog-error-symbolic", "error_outline"),
        entry("exclamationmark.triangle",           "\u{E7BA}", "dialog-warning-symbolic", "warning"),
        entry("checkmark.circle",                   "\u{E930}", "emblem-ok-symbolic", "check_circle"),
        entry("xmark.circle",                       "\u{EA39}", "window-close-symbolic", "cancel"),
        entry("circle",                             "\u{EA3A}", "radio-symbolic", "radio_button_unchecked"),
        entry("circle.fill",                        "\u{EA3B}", "radio-checked-symbolic", "circle"),
        entry("square",                             "\u{E739}", "checkbox-symbolic", "check_box_outline_blank"),
        entry("checkmark.square",                   "\u{E73A}", "checkbox-checked-symbolic", "check_box"),
        entry("list.bullet",                        "\u{E8FD}", "view-list-symbolic", "format_list_bulleted"),
        entry("square.grid.2x2",                    "\u{F0E2}", "view-grid-symbolic", "grid_view"),
        entry("text.alignleft",                     "\u{E8E4}", "format-justify-left-symbolic", "format_align_left"),
        entry("textformat",                         "\u{E8D2}", "format-text-symbolic", "text_fields"),
        entry("textformat.size",                    "\u{E8E9}", "format-text-symbolic", "format_size"),
        entry("bold",                               "\u{E8DD}", "format-text-bold-symbolic", "format_bold"),
        entry("italic",                             "\u{E8DB}", "format-text-italic-symbolic", "format_italic"),
        entry("underline",                          "\u{E8DC}", "format-text-underline-symbolic", "format_underlined"),
        entry("delete.left",                        "\u{E750}", "edit-clear-symbolic", "backspace"),
        entry("chart.bar",                          "\u{E9F9}", "utilities-system-monitor-symbolic", "bar_chart"),
        entry("chart.pie",                          "\u{EB05}", "utilities-system-monitor-symbolic", "pie_chart"),
        entry("chart.line.uptrend.xyaxis",          "\u{E9D2}", "utilities-system-monitor-symbolic", "show_chart"),
        entry("sparkles",                           "\u{F4A5}", "starred-symbolic", "auto_awesome"),
        entry("cube",                               "\u{F158}", "package-x-generic-symbolic", "view_in_ar"),
        entry("flame",                              "\u{ECAD}", "weather-severe-alert-symbolic", "local_fire_department"),
        entry("building.columns",                   "\u{EC08}", "bank-symbolic", "account_balance"),
        entry("square.stack.3d.up",                 "\u{E81E}", "view-paged-symbolic", "layers"),
        entry("checklist",                          "\u{E9D5}", "view-list-bullet-symbolic", "checklist"),
        entry("list.clipboard",                     "\u{F0E3}", "edit-paste-symbolic", "assignment"),
    ])
}
