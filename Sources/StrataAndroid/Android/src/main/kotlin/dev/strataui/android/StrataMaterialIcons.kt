package dev.strataui.android

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.Assignment
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.automirrored.rounded.DirectionsBike
import androidx.compose.material.icons.automirrored.rounded.DirectionsRun
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.automirrored.rounded.FormatAlignLeft
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.LibraryBooks
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.automirrored.rounded.NoteAdd
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.automirrored.rounded.Redo
import androidx.compose.material.icons.automirrored.rounded.RotateRight
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.automirrored.rounded.ShowChart
import androidx.compose.material.icons.automirrored.rounded.StickyNote2
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.automirrored.rounded.ViewSidebar
import androidx.compose.material.icons.automirrored.rounded.VolumeOff
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.*
import androidx.compose.ui.graphics.vector.ImageVector

/**
 * Resolves every Material icon name emitted by Swift `StrataCore`'s `SemanticSymbol` table
 * to its Jetpack Compose `Icons.Rounded` / `Icons.AutoMirrored.Rounded` vector.
 * Unknown names degrade to [Icons.AutoMirrored.Rounded.HelpOutline] (`help_outline`).
 */
internal fun resolveMaterialIcon(name: String): ImageVector = when (name) {
    "ac_unit" -> Icons.Rounded.AcUnit
    "account_balance" -> Icons.Rounded.AccountBalance
    "account_circle" -> Icons.Rounded.AccountCircle
    "add" -> Icons.Rounded.Add
    "alarm" -> Icons.Rounded.Alarm
    "apartment" -> Icons.Rounded.Apartment
    "archive" -> Icons.Rounded.Archive
    "arrow_back" -> Icons.AutoMirrored.Rounded.ArrowBack
    "arrow_downward" -> Icons.Rounded.ArrowDownward
    "arrow_forward" -> Icons.AutoMirrored.Rounded.ArrowForward
    "arrow_upward" -> Icons.Rounded.ArrowUpward
    "assignment" -> Icons.AutoMirrored.Rounded.Assignment
    "attach_file" -> Icons.Rounded.AttachFile
    "auto_awesome" -> Icons.Rounded.AutoAwesome
    "auto_fix_high" -> Icons.Rounded.AutoFixHigh
    "backspace" -> Icons.AutoMirrored.Rounded.Backspace
    "badge" -> Icons.Rounded.Badge
    "bar_chart" -> Icons.Rounded.BarChart
    "battery_full" -> Icons.Rounded.BatteryFull
    "bed" -> Icons.Rounded.Bed
    "bolt" -> Icons.Rounded.Bolt
    "bookmark" -> Icons.Rounded.Bookmark
    "bookmark_border" -> Icons.Rounded.BookmarkBorder
    "brush" -> Icons.Rounded.Brush
    "build" -> Icons.Rounded.Build
    "cake" -> Icons.Rounded.Cake
    "calendar_today" -> Icons.Rounded.CalendarToday
    "call" -> Icons.Rounded.Call
    "call_end" -> Icons.Rounded.CallEnd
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
    "cloud" -> Icons.Rounded.Cloud
    "cloud_download" -> Icons.Rounded.CloudDownload
    "cloud_upload" -> Icons.Rounded.CloudUpload
    "code" -> Icons.Rounded.Code
    "colorize" -> Icons.Rounded.Colorize
    "content_copy" -> Icons.Rounded.ContentCopy
    "content_cut" -> Icons.Rounded.ContentCut
    "content_paste" -> Icons.Rounded.ContentPaste
    "create_new_folder" -> Icons.Rounded.CreateNewFolder
    "credit_card" -> Icons.Rounded.CreditCard
    "crop" -> Icons.Rounded.Crop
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
    "download" -> Icons.Rounded.Download
    "drafts" -> Icons.Rounded.Drafts
    "draw" -> Icons.Rounded.Draw
    "eco" -> Icons.Rounded.Eco
    "edit" -> Icons.Rounded.Edit
    "emoji_events" -> Icons.Rounded.EmojiEvents
    "error_outline" -> Icons.Rounded.ErrorOutline
    "expand_less" -> Icons.Rounded.ExpandLess
    "expand_more" -> Icons.Rounded.ExpandMore
    "favorite" -> Icons.Rounded.Favorite
    "favorite_border" -> Icons.Rounded.FavoriteBorder
    "file_download" -> Icons.Rounded.FileDownload
    "file_upload" -> Icons.Rounded.FileUpload
    "filter_list" -> Icons.Rounded.FilterList
    "flag" -> Icons.Rounded.Flag
    "flight" -> Icons.Rounded.Flight
    "folder" -> Icons.Rounded.Folder
    "format_align_left" -> Icons.AutoMirrored.Rounded.FormatAlignLeft
    "format_bold" -> Icons.Rounded.FormatBold
    "format_italic" -> Icons.Rounded.FormatItalic
    "format_list_bulleted" -> Icons.AutoMirrored.Rounded.FormatListBulleted
    "format_list_numbered" -> Icons.Rounded.FormatListNumbered
    "format_quote" -> Icons.Rounded.FormatQuote
    "format_size" -> Icons.Rounded.FormatSize
    "format_underlined" -> Icons.Rounded.FormatUnderlined
    "forum" -> Icons.Rounded.Forum
    "front_hand" -> Icons.Rounded.FrontHand
    "fullscreen" -> Icons.Rounded.Fullscreen
    "fullscreen_exit" -> Icons.Rounded.FullscreenExit
    "grid_view" -> Icons.Rounded.GridView
    "group" -> Icons.Rounded.Group
    "headphones" -> Icons.Rounded.Headphones
    "help_outline" -> Icons.AutoMirrored.Rounded.HelpOutline
    "history" -> Icons.Rounded.History
    "home" -> Icons.Rounded.Home
    "hourglass_empty" -> Icons.Rounded.HourglassEmpty
    "image" -> Icons.Rounded.Image
    "inbox" -> Icons.Rounded.Inbox
    "info" -> Icons.Rounded.Info
    "inventory_2" -> Icons.Rounded.Inventory2
    "key" -> Icons.Rounded.Key
    "keyboard" -> Icons.Rounded.Keyboard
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
    "mail" -> Icons.Rounded.Mail
    "map" -> Icons.Rounded.Map
    "medical_services" -> Icons.Rounded.MedicalServices
    "medication" -> Icons.Rounded.Medication
    "memory" -> Icons.Rounded.Memory
    "menu" -> Icons.Rounded.Menu
    "menu_book" -> Icons.AutoMirrored.Rounded.MenuBook
    "mic" -> Icons.Rounded.Mic
    "mic_off" -> Icons.Rounded.MicOff
    "monitor_heart" -> Icons.Rounded.MonitorHeart
    "more_horiz" -> Icons.Rounded.MoreHoriz
    "movie" -> Icons.Rounded.Movie
    "music_note" -> Icons.Rounded.MusicNote
    "near_me" -> Icons.Rounded.NearMe
    "note_add" -> Icons.AutoMirrored.Rounded.NoteAdd
    "notifications" -> Icons.Rounded.Notifications
    "notifications_off" -> Icons.Rounded.NotificationsOff
    "open_in_new" -> Icons.AutoMirrored.Rounded.OpenInNew
    "palette" -> Icons.Rounded.Palette
    "pause" -> Icons.Rounded.Pause
    "payments" -> Icons.Rounded.Payments
    "person" -> Icons.Rounded.Person
    "person_add" -> Icons.Rounded.PersonAdd
    "pets" -> Icons.Rounded.Pets
    "photo_camera" -> Icons.Rounded.PhotoCamera
    "photo_library" -> Icons.Rounded.PhotoLibrary
    "pie_chart" -> Icons.Rounded.PieChart
    "place" -> Icons.Rounded.Place
    "play_arrow" -> Icons.Rounded.PlayArrow
    "podcasts" -> Icons.Rounded.Podcasts
    "power_settings_new" -> Icons.Rounded.PowerSettingsNew
    "print" -> Icons.Rounded.Print
    "push_pin" -> Icons.Rounded.PushPin
    "qr_code" -> Icons.Rounded.QrCode
    "qr_code_scanner" -> Icons.Rounded.QrCodeScanner
    "radio_button_unchecked" -> Icons.Rounded.RadioButtonUnchecked
    "redo" -> Icons.AutoMirrored.Rounded.Redo
    "refresh" -> Icons.Rounded.Refresh
    "remove" -> Icons.Rounded.Remove
    "repeat" -> Icons.Rounded.Repeat
    "restaurant" -> Icons.Rounded.Restaurant
    "rotate_right" -> Icons.AutoMirrored.Rounded.RotateRight
    "save" -> Icons.Rounded.Save
    "schedule" -> Icons.Rounded.Schedule
    "school" -> Icons.Rounded.School
    "search" -> Icons.Rounded.Search
    "sell" -> Icons.Rounded.Sell
    "send" -> Icons.AutoMirrored.Rounded.Send
    "settings" -> Icons.Rounded.Settings
    "share" -> Icons.Rounded.Share
    "shield" -> Icons.Rounded.Shield
    "shopping_bag" -> Icons.Rounded.ShoppingBag
    "shopping_cart" -> Icons.Rounded.ShoppingCart
    "show_chart" -> Icons.AutoMirrored.Rounded.ShowChart
    "shuffle" -> Icons.Rounded.Shuffle
    "skip_next" -> Icons.Rounded.SkipNext
    "skip_previous" -> Icons.Rounded.SkipPrevious
    "smartphone" -> Icons.Rounded.Smartphone
    "speaker" -> Icons.Rounded.Speaker
    "sports_esports" -> Icons.Rounded.SportsEsports
    "star" -> Icons.Rounded.Star
    "star_border" -> Icons.Rounded.StarBorder
    "sticky_note_2" -> Icons.AutoMirrored.Rounded.StickyNote2
    "stop" -> Icons.Rounded.Stop
    "storage" -> Icons.Rounded.Storage
    "straighten" -> Icons.Rounded.Straighten
    "swap_vert" -> Icons.Rounded.SwapVert
    "sync" -> Icons.Rounded.Sync
    "table_chart" -> Icons.Rounded.TableChart
    "terminal" -> Icons.Rounded.Terminal
    "text_fields" -> Icons.Rounded.TextFields
    "thermostat" -> Icons.Rounded.Thermostat
    "thumb_down" -> Icons.Rounded.ThumbDown
    "thumb_up" -> Icons.Rounded.ThumbUp
    "timer" -> Icons.Rounded.Timer
    "tune" -> Icons.Rounded.Tune
    "tv" -> Icons.Rounded.Tv
    "umbrella" -> Icons.Rounded.Umbrella
    "undo" -> Icons.AutoMirrored.Rounded.Undo
    "upload" -> Icons.Rounded.Upload
    "verified_user" -> Icons.Rounded.VerifiedUser
    "videocam" -> Icons.Rounded.Videocam
    "videocam_off" -> Icons.Rounded.VideocamOff
    "view_column" -> Icons.Rounded.ViewColumn
    "view_in_ar" -> Icons.Rounded.ViewInAr
    "view_sidebar" -> Icons.AutoMirrored.Rounded.ViewSidebar
    "visibility" -> Icons.Rounded.Visibility
    "visibility_off" -> Icons.Rounded.VisibilityOff
    "volume_off" -> Icons.AutoMirrored.Rounded.VolumeOff
    "volume_up" -> Icons.AutoMirrored.Rounded.VolumeUp
    "warning" -> Icons.Rounded.Warning
    "water_drop" -> Icons.Rounded.WaterDrop
    "wb_cloudy" -> Icons.Rounded.WbCloudy
    "web_asset" -> Icons.Rounded.WebAsset
    "wifi" -> Icons.Rounded.Wifi
    "wifi_off" -> Icons.Rounded.WifiOff
    "work" -> Icons.Rounded.Work
    "zoom_in" -> Icons.Rounded.ZoomIn
    "zoom_out" -> Icons.Rounded.ZoomOut
    else -> Icons.AutoMirrored.Rounded.HelpOutline
}
