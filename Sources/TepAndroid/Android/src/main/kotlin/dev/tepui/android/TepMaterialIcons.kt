package dev.tepui.android

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.Article
import androidx.compose.material.icons.automirrored.rounded.Assignment
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.automirrored.rounded.DirectionsBike
import androidx.compose.material.icons.automirrored.rounded.DirectionsRun
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.automirrored.rounded.FormatAlignLeft
import androidx.compose.material.icons.automirrored.rounded.FormatAlignRight
import androidx.compose.material.icons.automirrored.rounded.FormatIndentDecrease
import androidx.compose.material.icons.automirrored.rounded.FormatIndentIncrease
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.automirrored.rounded.Forward
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.Label
import androidx.compose.material.icons.automirrored.rounded.LibraryBooks
import androidx.compose.material.icons.automirrored.rounded.Login
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.automirrored.rounded.NoteAdd
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.automirrored.rounded.Redo
import androidx.compose.material.icons.automirrored.rounded.Reply
import androidx.compose.material.icons.automirrored.rounded.RotateRight
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.automirrored.rounded.ShowChart
import androidx.compose.material.icons.automirrored.rounded.StickyNote2
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.automirrored.rounded.ViewSidebar
import androidx.compose.material.icons.automirrored.rounded.VolumeDown
import androidx.compose.material.icons.automirrored.rounded.VolumeOff
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.*
import androidx.compose.ui.graphics.vector.ImageVector

/**
 * Resolves every Material icon name emitted by Swift `TepCore`'s `SemanticSymbol` table
 * to its Jetpack Compose `Icons.Rounded` / `Icons.AutoMirrored.Rounded` vector.
 * Unknown names degrade to [Icons.AutoMirrored.Rounded.HelpOutline] (`help_outline`).
 */
internal fun resolveMaterialIcon(name: String): ImageVector = when (name) {
    "ac_unit" -> Icons.Rounded.AcUnit
    "account_balance" -> Icons.Rounded.AccountBalance
    "account_circle" -> Icons.Rounded.AccountCircle
    "add" -> Icons.Rounded.Add
    "add_box" -> Icons.Rounded.AddBox
    "add_link" -> Icons.Rounded.AddLink
    "add_photo_alternate" -> Icons.Rounded.AddPhotoAlternate
    "add_shopping_cart" -> Icons.Rounded.AddShoppingCart
    "admin_panel_settings" -> Icons.Rounded.AdminPanelSettings
    "air" -> Icons.Rounded.Air
    "alarm" -> Icons.Rounded.Alarm
    "album" -> Icons.Rounded.Album
    "alternate_email" -> Icons.Rounded.AlternateEmail
    "apartment" -> Icons.Rounded.Apartment
    "apps" -> Icons.Rounded.Apps
    "archive" -> Icons.Rounded.Archive
    "arrow_back" -> Icons.AutoMirrored.Rounded.ArrowBack
    "arrow_circle_left" -> Icons.Rounded.ArrowCircleLeft
    "arrow_circle_right" -> Icons.Rounded.ArrowCircleRight
    "arrow_circle_up" -> Icons.Rounded.ArrowCircleUp
    "arrow_downward" -> Icons.Rounded.ArrowDownward
    "arrow_forward" -> Icons.AutoMirrored.Rounded.ArrowForward
    "arrow_upward" -> Icons.Rounded.ArrowUpward
    "article" -> Icons.AutoMirrored.Rounded.Article
    "assignment" -> Icons.AutoMirrored.Rounded.Assignment
    "attach_file" -> Icons.Rounded.AttachFile
    "attach_money" -> Icons.Rounded.AttachMoney
    "auto_awesome" -> Icons.Rounded.AutoAwesome
    "auto_fix_high" -> Icons.Rounded.AutoFixHigh
    "auto_fix_normal" -> Icons.Rounded.AutoFixNormal
    "backspace" -> Icons.AutoMirrored.Rounded.Backspace
    "badge" -> Icons.Rounded.Badge
    "balance" -> Icons.Rounded.Balance
    "bar_chart" -> Icons.Rounded.BarChart
    "battery_2_bar" -> Icons.Rounded.Battery2Bar
    "battery_4_bar" -> Icons.Rounded.Battery4Bar
    "battery_6_bar" -> Icons.Rounded.Battery6Bar
    "battery_charging_full" -> Icons.Rounded.BatteryChargingFull
    "battery_full" -> Icons.Rounded.BatteryFull
    "bed" -> Icons.Rounded.Bed
    "block" -> Icons.Rounded.Block
    "bolt" -> Icons.Rounded.Bolt
    "book" -> Icons.Rounded.Book
    "bookmark" -> Icons.Rounded.Bookmark
    "bookmark_border" -> Icons.Rounded.BookmarkBorder
    "border_color" -> Icons.Rounded.BorderColor
    "brush" -> Icons.Rounded.Brush
    "bug_report" -> Icons.Rounded.BugReport
    "build" -> Icons.Rounded.Build
    "cake" -> Icons.Rounded.Cake
    "calendar_month" -> Icons.Rounded.CalendarMonth
    "calendar_today" -> Icons.Rounded.CalendarToday
    "call" -> Icons.Rounded.Call
    "call_end" -> Icons.Rounded.CallEnd
    "cameraswitch" -> Icons.Rounded.Cameraswitch
    "campaign" -> Icons.Rounded.Campaign
    "cancel" -> Icons.Rounded.Cancel
    "card_giftcard" -> Icons.Rounded.CardGiftcard
    "chat_bubble_outline" -> Icons.Rounded.ChatBubbleOutline
    "check" -> Icons.Rounded.Check
    "check_box" -> Icons.Rounded.CheckBox
    "check_box_outline_blank" -> Icons.Rounded.CheckBoxOutlineBlank
    "check_circle" -> Icons.Rounded.CheckCircle
    "checklist" -> Icons.Rounded.Checklist
    "chevron_left" -> Icons.Rounded.ChevronLeft
    "chevron_right" -> Icons.Rounded.ChevronRight
    "circle" -> Icons.Rounded.Circle
    "close" -> Icons.Rounded.Close
    "closed_caption" -> Icons.Rounded.ClosedCaption
    "cloud" -> Icons.Rounded.Cloud
    "cloud_download" -> Icons.Rounded.CloudDownload
    "cloud_upload" -> Icons.Rounded.CloudUpload
    "code" -> Icons.Rounded.Code
    "colorize" -> Icons.Rounded.Colorize
    "confirmation_number" -> Icons.Rounded.ConfirmationNumber
    "content_copy" -> Icons.Rounded.ContentCopy
    "content_cut" -> Icons.Rounded.ContentCut
    "content_paste" -> Icons.Rounded.ContentPaste
    "contrast" -> Icons.Rounded.Contrast
    "create_new_folder" -> Icons.Rounded.CreateNewFolder
    "credit_card" -> Icons.Rounded.CreditCard
    "crop" -> Icons.Rounded.Crop
    "currency_pound" -> Icons.Rounded.CurrencyPound
    "currency_yen" -> Icons.Rounded.CurrencyYen
    "dark_mode" -> Icons.Rounded.DarkMode
    "delete" -> Icons.Rounded.Delete
    "description" -> Icons.Rounded.Description
    "desktop_windows" -> Icons.Rounded.DesktopWindows
    "directions_bike" -> Icons.AutoMirrored.Rounded.DirectionsBike
    "directions_boat" -> Icons.Rounded.DirectionsBoat
    "directions_bus" -> Icons.Rounded.DirectionsBus
    "directions_car" -> Icons.Rounded.DirectionsCar
    "directions_run" -> Icons.AutoMirrored.Rounded.DirectionsRun
    "directions_transit" -> Icons.Rounded.DirectionsTransit
    "directions_walk" -> Icons.AutoMirrored.Rounded.DirectionsWalk
    "dns" -> Icons.Rounded.Dns
    "dock" -> Icons.Rounded.Dock
    "download" -> Icons.Rounded.Download
    "drafts" -> Icons.Rounded.Drafts
    "draw" -> Icons.Rounded.Draw
    "eco" -> Icons.Rounded.Eco
    "edit" -> Icons.Rounded.Edit
    "edit_note" -> Icons.Rounded.EditNote
    "emoji_events" -> Icons.Rounded.EmojiEvents
    "error_outline" -> Icons.Rounded.ErrorOutline
    "euro" -> Icons.Rounded.Euro
    "event_available" -> Icons.Rounded.EventAvailable
    "expand_less" -> Icons.Rounded.ExpandLess
    "expand_more" -> Icons.Rounded.ExpandMore
    "explore" -> Icons.Rounded.Explore
    "extension" -> Icons.Rounded.Extension
    "face" -> Icons.Rounded.Face
    "favorite" -> Icons.Rounded.Favorite
    "favorite_border" -> Icons.Rounded.FavoriteBorder
    "fiber_manual_record" -> Icons.Rounded.FiberManualRecord
    "file_download" -> Icons.Rounded.FileDownload
    "file_upload" -> Icons.Rounded.FileUpload
    "filter_drama" -> Icons.Rounded.FilterDrama
    "filter_list" -> Icons.Rounded.FilterList
    "find_in_page" -> Icons.Rounded.FindInPage
    "fingerprint" -> Icons.Rounded.Fingerprint
    "flag" -> Icons.Rounded.Flag
    "flash_off" -> Icons.Rounded.FlashOff
    "flashlight_off" -> Icons.Rounded.FlashlightOff
    "flashlight_on" -> Icons.Rounded.FlashlightOn
    "flight" -> Icons.Rounded.Flight
    "folder" -> Icons.Rounded.Folder
    "folder_off" -> Icons.Rounded.FolderOff
    "folder_zip" -> Icons.Rounded.FolderZip
    "format_align_center" -> Icons.Rounded.FormatAlignCenter
    "format_align_left" -> Icons.AutoMirrored.Rounded.FormatAlignLeft
    "format_align_right" -> Icons.AutoMirrored.Rounded.FormatAlignRight
    "format_bold" -> Icons.Rounded.FormatBold
    "format_indent_decrease" -> Icons.AutoMirrored.Rounded.FormatIndentDecrease
    "format_indent_increase" -> Icons.AutoMirrored.Rounded.FormatIndentIncrease
    "format_italic" -> Icons.Rounded.FormatItalic
    "format_list_bulleted" -> Icons.AutoMirrored.Rounded.FormatListBulleted
    "format_list_numbered" -> Icons.Rounded.FormatListNumbered
    "format_quote" -> Icons.Rounded.FormatQuote
    "format_size" -> Icons.Rounded.FormatSize
    "format_underlined" -> Icons.Rounded.FormatUnderlined
    "forum" -> Icons.Rounded.Forum
    "forward" -> Icons.AutoMirrored.Rounded.Forward
    "front_hand" -> Icons.Rounded.FrontHand
    "fullscreen" -> Icons.Rounded.Fullscreen
    "fullscreen_exit" -> Icons.Rounded.FullscreenExit
    "gpp_bad" -> Icons.Rounded.GppBad
    "gps_fixed" -> Icons.Rounded.GpsFixed
    "grain" -> Icons.Rounded.Grain
    "graphic_eq" -> Icons.Rounded.GraphicEq
    "grid_view" -> Icons.Rounded.GridView
    "group" -> Icons.Rounded.Group
    "groups" -> Icons.Rounded.Groups
    "headphones" -> Icons.Rounded.Headphones
    "help_outline" -> Icons.AutoMirrored.Rounded.HelpOutline
    "history" -> Icons.Rounded.History
    "home" -> Icons.Rounded.Home
    "hourglass_empty" -> Icons.Rounded.HourglassEmpty
    "hourglass_top" -> Icons.Rounded.HourglassTop
    "hub" -> Icons.Rounded.Hub
    "image" -> Icons.Rounded.Image
    "inbox" -> Icons.Rounded.Inbox
    "indeterminate_check_box" -> Icons.Rounded.IndeterminateCheckBox
    "info" -> Icons.Rounded.Info
    "inventory_2" -> Icons.Rounded.Inventory2
    "key" -> Icons.Rounded.Key
    "keyboard" -> Icons.Rounded.Keyboard
    "keyboard_command_key" -> Icons.Rounded.KeyboardCommandKey
    "keyboard_option_key" -> Icons.Rounded.KeyboardOptionKey
    "label" -> Icons.AutoMirrored.Rounded.Label
    "lan" -> Icons.Rounded.Lan
    "language" -> Icons.Rounded.Language
    "laptop" -> Icons.Rounded.Laptop
    "layers" -> Icons.Rounded.Layers
    "library_books" -> Icons.AutoMirrored.Rounded.LibraryBooks
    "light_mode" -> Icons.Rounded.LightMode
    "lightbulb" -> Icons.Rounded.Lightbulb
    "link" -> Icons.Rounded.Link
    "local_cafe" -> Icons.Rounded.LocalCafe
    "local_fire_department" -> Icons.Rounded.LocalFireDepartment
    "local_gas_station" -> Icons.Rounded.LocalGasStation
    "lock" -> Icons.Rounded.Lock
    "lock_open" -> Icons.Rounded.LockOpen
    "login" -> Icons.AutoMirrored.Rounded.Login
    "logout" -> Icons.AutoMirrored.Rounded.Logout
    "luggage" -> Icons.Rounded.Luggage
    "mail" -> Icons.Rounded.Mail
    "map" -> Icons.Rounded.Map
    "mark_email_unread" -> Icons.Rounded.MarkEmailUnread
    "medical_services" -> Icons.Rounded.MedicalServices
    "medication" -> Icons.Rounded.Medication
    "memory" -> Icons.Rounded.Memory
    "menu" -> Icons.Rounded.Menu
    "menu_book" -> Icons.AutoMirrored.Rounded.MenuBook
    "mic" -> Icons.Rounded.Mic
    "mic_off" -> Icons.Rounded.MicOff
    "monitor_heart" -> Icons.Rounded.MonitorHeart
    "more_horiz" -> Icons.Rounded.MoreHoriz
    "mouse" -> Icons.Rounded.Mouse
    "move_to_inbox" -> Icons.Rounded.MoveToInbox
    "movie" -> Icons.Rounded.Movie
    "music_note" -> Icons.Rounded.MusicNote
    "near_me" -> Icons.Rounded.NearMe
    "newspaper" -> Icons.Rounded.Newspaper
    "nights_stay" -> Icons.Rounded.NightsStay
    "north_east" -> Icons.Rounded.NorthEast
    "north_west" -> Icons.Rounded.NorthWest
    "note_add" -> Icons.AutoMirrored.Rounded.NoteAdd
    "notifications" -> Icons.Rounded.Notifications
    "notifications_active" -> Icons.Rounded.NotificationsActive
    "notifications_off" -> Icons.Rounded.NotificationsOff
    "open_in_new" -> Icons.AutoMirrored.Rounded.OpenInNew
    "outbox" -> Icons.Rounded.Outbox
    "paid" -> Icons.Rounded.Paid
    "palette" -> Icons.Rounded.Palette
    "pause" -> Icons.Rounded.Pause
    "pause_circle" -> Icons.Rounded.PauseCircle
    "payments" -> Icons.Rounded.Payments
    "person" -> Icons.Rounded.Person
    "person_add" -> Icons.Rounded.PersonAdd
    "person_remove" -> Icons.Rounded.PersonRemove
    "pets" -> Icons.Rounded.Pets
    "photo_camera" -> Icons.Rounded.PhotoCamera
    "photo_library" -> Icons.Rounded.PhotoLibrary
    "pie_chart" -> Icons.Rounded.PieChart
    "place" -> Icons.Rounded.Place
    "play_arrow" -> Icons.Rounded.PlayArrow
    "play_circle" -> Icons.Rounded.PlayCircle
    "podcasts" -> Icons.Rounded.Podcasts
    "post_add" -> Icons.Rounded.PostAdd
    "power_settings_new" -> Icons.Rounded.PowerSettingsNew
    "print" -> Icons.Rounded.Print
    "public" -> Icons.Rounded.Public
    "push_pin" -> Icons.Rounded.PushPin
    "qr_code" -> Icons.Rounded.QrCode
    "qr_code_scanner" -> Icons.Rounded.QrCodeScanner
    "queue_music" -> Icons.AutoMirrored.Rounded.QueueMusic
    "radio_button_unchecked" -> Icons.Rounded.RadioButtonUnchecked
    "redo" -> Icons.AutoMirrored.Rounded.Redo
    "refresh" -> Icons.Rounded.Refresh
    "remove" -> Icons.Rounded.Remove
    "repeat" -> Icons.Rounded.Repeat
    "replay" -> Icons.Rounded.Replay
    "reply" -> Icons.AutoMirrored.Rounded.Reply
    "restaurant" -> Icons.Rounded.Restaurant
    "rotate_right" -> Icons.AutoMirrored.Rounded.RotateRight
    "save" -> Icons.Rounded.Save
    "scanner" -> Icons.Rounded.Scanner
    "schedule" -> Icons.Rounded.Schedule
    "school" -> Icons.Rounded.School
    "science" -> Icons.Rounded.Science
    "search" -> Icons.Rounded.Search
    "sell" -> Icons.Rounded.Sell
    "send" -> Icons.AutoMirrored.Rounded.Send
    "sentiment_satisfied" -> Icons.Rounded.SentimentSatisfied
    "settings" -> Icons.Rounded.Settings
    "settings_applications" -> Icons.Rounded.SettingsApplications
    "share" -> Icons.Rounded.Share
    "shield" -> Icons.Rounded.Shield
    "shopping_bag" -> Icons.Rounded.ShoppingBag
    "shopping_cart" -> Icons.Rounded.ShoppingCart
    "show_chart" -> Icons.AutoMirrored.Rounded.ShowChart
    "shuffle" -> Icons.Rounded.Shuffle
    "skip_next" -> Icons.Rounded.SkipNext
    "skip_previous" -> Icons.Rounded.SkipPrevious
    "smartphone" -> Icons.Rounded.Smartphone
    "south_east" -> Icons.Rounded.SouthEast
    "south_west" -> Icons.Rounded.SouthWest
    "speaker" -> Icons.Rounded.Speaker
    "speed" -> Icons.Rounded.Speed
    "splitscreen" -> Icons.Rounded.Splitscreen
    "sports_esports" -> Icons.Rounded.SportsEsports
    "star" -> Icons.Rounded.Star
    "star_border" -> Icons.Rounded.StarBorder
    "sticky_note_2" -> Icons.AutoMirrored.Rounded.StickyNote2
    "stop" -> Icons.Rounded.Stop
    "stop_circle" -> Icons.Rounded.StopCircle
    "storage" -> Icons.Rounded.Storage
    "storefront" -> Icons.Rounded.Storefront
    "straighten" -> Icons.Rounded.Straighten
    "strikethrough_s" -> Icons.Rounded.StrikethroughS
    "swap_horiz" -> Icons.Rounded.SwapHoriz
    "swap_vert" -> Icons.Rounded.SwapVert
    "sync" -> Icons.Rounded.Sync
    "table_chart" -> Icons.Rounded.TableChart
    "tablet" -> Icons.Rounded.Tablet
    "tag" -> Icons.Rounded.Tag
    "terminal" -> Icons.Rounded.Terminal
    "text_fields" -> Icons.Rounded.TextFields
    "thermostat" -> Icons.Rounded.Thermostat
    "thumb_down" -> Icons.Rounded.ThumbDown
    "thumb_up" -> Icons.Rounded.ThumbUp
    "thunderstorm" -> Icons.Rounded.Thunderstorm
    "timeline" -> Icons.Rounded.Timeline
    "timer" -> Icons.Rounded.Timer
    "tornado" -> Icons.Rounded.Tornado
    "tour" -> Icons.Rounded.Tour
    "tune" -> Icons.Rounded.Tune
    "tv" -> Icons.Rounded.Tv
    "umbrella" -> Icons.Rounded.Umbrella
    "undo" -> Icons.AutoMirrored.Rounded.Undo
    "unfold_more" -> Icons.Rounded.UnfoldMore
    "upload" -> Icons.Rounded.Upload
    "verified_user" -> Icons.Rounded.VerifiedUser
    "video_call" -> Icons.Rounded.VideoCall
    "videocam" -> Icons.Rounded.Videocam
    "videocam_off" -> Icons.Rounded.VideocamOff
    "view_agenda" -> Icons.Rounded.ViewAgenda
    "view_column" -> Icons.Rounded.ViewColumn
    "view_in_ar" -> Icons.Rounded.ViewInAr
    "view_sidebar" -> Icons.AutoMirrored.Rounded.ViewSidebar
    "view_stream" -> Icons.Rounded.ViewStream
    "visibility" -> Icons.Rounded.Visibility
    "visibility_off" -> Icons.Rounded.VisibilityOff
    "volume_down" -> Icons.AutoMirrored.Rounded.VolumeDown
    "volume_off" -> Icons.AutoMirrored.Rounded.VolumeOff
    "volume_up" -> Icons.AutoMirrored.Rounded.VolumeUp
    "warning" -> Icons.Rounded.Warning
    "watch" -> Icons.Rounded.Watch
    "water_drop" -> Icons.Rounded.WaterDrop
    "wb_cloudy" -> Icons.Rounded.WbCloudy
    "wb_twilight" -> Icons.Rounded.WbTwilight
    "web" -> Icons.Rounded.Web
    "web_asset" -> Icons.Rounded.WebAsset
    "wifi" -> Icons.Rounded.Wifi
    "wifi_off" -> Icons.Rounded.WifiOff
    "work" -> Icons.Rounded.Work
    "workspace_premium" -> Icons.Rounded.WorkspacePremium
    "workspaces" -> Icons.Rounded.Workspaces
    "zoom_in" -> Icons.Rounded.ZoomIn
    "zoom_out" -> Icons.Rounded.ZoomOut
    else -> Icons.AutoMirrored.Rounded.HelpOutline
}
