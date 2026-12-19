package dev.strataui.android

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.Assignment
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.automirrored.rounded.FormatAlignLeft
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.LibraryBooks
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.automirrored.rounded.Redo
import androidx.compose.material.icons.automirrored.rounded.RotateRight
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.automirrored.rounded.ShowChart
import androidx.compose.material.icons.automirrored.rounded.StickyNote2
import androidx.compose.material.icons.automirrored.rounded.Undo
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
    "account_balance" -> Icons.Rounded.AccountBalance
    "account_circle" -> Icons.Rounded.AccountCircle
    "add" -> Icons.Rounded.Add
    "alarm" -> Icons.Rounded.Alarm
    "archive" -> Icons.Rounded.Archive
    "arrow_back" -> Icons.AutoMirrored.Rounded.ArrowBack
    "arrow_downward" -> Icons.Rounded.ArrowDownward
    "arrow_forward" -> Icons.AutoMirrored.Rounded.ArrowForward
    "arrow_upward" -> Icons.Rounded.ArrowUpward
    "assignment" -> Icons.AutoMirrored.Rounded.Assignment
    "attach_file" -> Icons.Rounded.AttachFile
    "auto_awesome" -> Icons.Rounded.AutoAwesome
    "backspace" -> Icons.AutoMirrored.Rounded.Backspace
    "bar_chart" -> Icons.Rounded.BarChart
    "battery_full" -> Icons.Rounded.BatteryFull
    "bolt" -> Icons.Rounded.Bolt
    "bookmark" -> Icons.Rounded.Bookmark
    "bookmark_border" -> Icons.Rounded.BookmarkBorder
    "brush" -> Icons.Rounded.Brush
    "build" -> Icons.Rounded.Build
    "calendar_today" -> Icons.Rounded.CalendarToday
    "call" -> Icons.Rounded.Call
    "cancel" -> Icons.Rounded.Cancel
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
    "directions_car" -> Icons.Rounded.DirectionsCar
    "download" -> Icons.Rounded.Download
    "drafts" -> Icons.Rounded.Drafts
    "edit" -> Icons.Rounded.Edit
    "error_outline" -> Icons.Rounded.ErrorOutline
    "expand_less" -> Icons.Rounded.ExpandLess
    "expand_more" -> Icons.Rounded.ExpandMore
    "favorite" -> Icons.Rounded.Favorite
    "favorite_border" -> Icons.Rounded.FavoriteBorder
    "filter_list" -> Icons.Rounded.FilterList
    "flag" -> Icons.Rounded.Flag
    "flight" -> Icons.Rounded.Flight
    "folder" -> Icons.Rounded.Folder
    "format_align_left" -> Icons.AutoMirrored.Rounded.FormatAlignLeft
    "format_bold" -> Icons.Rounded.FormatBold
    "format_italic" -> Icons.Rounded.FormatItalic
    "format_list_bulleted" -> Icons.AutoMirrored.Rounded.FormatListBulleted
    "format_size" -> Icons.Rounded.FormatSize
    "format_underlined" -> Icons.Rounded.FormatUnderlined
    "forum" -> Icons.Rounded.Forum
    "fullscreen" -> Icons.Rounded.Fullscreen
    "fullscreen_exit" -> Icons.Rounded.FullscreenExit
    "grid_view" -> Icons.Rounded.GridView
    "group" -> Icons.Rounded.Group
    "headphones" -> Icons.Rounded.Headphones
    "help_outline" -> Icons.AutoMirrored.Rounded.HelpOutline
    "history" -> Icons.Rounded.History
    "home" -> Icons.Rounded.Home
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
    "local_fire_department" -> Icons.Rounded.LocalFireDepartment
    "lock" -> Icons.Rounded.Lock
    "lock_open" -> Icons.Rounded.LockOpen
    "mail" -> Icons.Rounded.Mail
    "map" -> Icons.Rounded.Map
    "menu" -> Icons.Rounded.Menu
    "menu_book" -> Icons.AutoMirrored.Rounded.MenuBook
    "mic" -> Icons.Rounded.Mic
    "mic_off" -> Icons.Rounded.MicOff
    "more_horiz" -> Icons.Rounded.MoreHoriz
    "movie" -> Icons.Rounded.Movie
    "music_note" -> Icons.Rounded.MusicNote
    "near_me" -> Icons.Rounded.NearMe
    "notifications" -> Icons.Rounded.Notifications
    "notifications_off" -> Icons.Rounded.NotificationsOff
    "open_in_new" -> Icons.AutoMirrored.Rounded.OpenInNew
    "palette" -> Icons.Rounded.Palette
    "pause" -> Icons.Rounded.Pause
    "person" -> Icons.Rounded.Person
    "person_add" -> Icons.Rounded.PersonAdd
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
    "radio_button_unchecked" -> Icons.Rounded.RadioButtonUnchecked
    "redo" -> Icons.AutoMirrored.Rounded.Redo
    "refresh" -> Icons.Rounded.Refresh
    "remove" -> Icons.Rounded.Remove
    "repeat" -> Icons.Rounded.Repeat
    "rotate_right" -> Icons.AutoMirrored.Rounded.RotateRight
    "save" -> Icons.Rounded.Save
    "schedule" -> Icons.Rounded.Schedule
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
    "swap_vert" -> Icons.Rounded.SwapVert
    "sync" -> Icons.Rounded.Sync
    "text_fields" -> Icons.Rounded.TextFields
    "thumb_down" -> Icons.Rounded.ThumbDown
    "thumb_up" -> Icons.Rounded.ThumbUp
    "timer" -> Icons.Rounded.Timer
    "tune" -> Icons.Rounded.Tune
    "tv" -> Icons.Rounded.Tv
    "undo" -> Icons.AutoMirrored.Rounded.Undo
    "upload" -> Icons.Rounded.Upload
    "videocam" -> Icons.Rounded.Videocam
    "view_in_ar" -> Icons.Rounded.ViewInAr
    "visibility" -> Icons.Rounded.Visibility
    "visibility_off" -> Icons.Rounded.VisibilityOff
    "volume_off" -> Icons.AutoMirrored.Rounded.VolumeOff
    "volume_up" -> Icons.AutoMirrored.Rounded.VolumeUp
    "warning" -> Icons.Rounded.Warning
    "wifi" -> Icons.Rounded.Wifi
    "zoom_in" -> Icons.Rounded.ZoomIn
    "zoom_out" -> Icons.Rounded.ZoomOut
    else -> Icons.AutoMirrored.Rounded.HelpOutline
}
