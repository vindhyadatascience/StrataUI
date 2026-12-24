package dev.tepui.android

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.Article
import androidx.compose.material.icons.automirrored.rounded.Assignment
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.automirrored.rounded.CallMade
import androidx.compose.material.icons.automirrored.rounded.CallMerge
import androidx.compose.material.icons.automirrored.rounded.CallReceived
import androidx.compose.material.icons.automirrored.rounded.CallSplit
import androidx.compose.material.icons.automirrored.rounded.Chat
import androidx.compose.material.icons.automirrored.rounded.Comment
import androidx.compose.material.icons.automirrored.rounded.CompareArrows
import androidx.compose.material.icons.automirrored.rounded.DirectionsBike
import androidx.compose.material.icons.automirrored.rounded.DirectionsRun
import androidx.compose.material.icons.automirrored.rounded.DirectionsWalk
import androidx.compose.material.icons.automirrored.rounded.ExitToApp
import androidx.compose.material.icons.automirrored.rounded.FactCheck
import androidx.compose.material.icons.automirrored.rounded.FormatAlignLeft
import androidx.compose.material.icons.automirrored.rounded.FormatAlignRight
import androidx.compose.material.icons.automirrored.rounded.FormatIndentDecrease
import androidx.compose.material.icons.automirrored.rounded.FormatIndentIncrease
import androidx.compose.material.icons.automirrored.rounded.FormatListBulleted
import androidx.compose.material.icons.automirrored.rounded.Forward
import androidx.compose.material.icons.automirrored.rounded.ForwardToInbox
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.automirrored.rounded.HelpCenter
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.KeyboardReturn
import androidx.compose.material.icons.automirrored.rounded.Label
import androidx.compose.material.icons.automirrored.rounded.LabelOff
import androidx.compose.material.icons.automirrored.rounded.LastPage
import androidx.compose.material.icons.automirrored.rounded.LibraryBooks
import androidx.compose.material.icons.automirrored.rounded.ListAlt
import androidx.compose.material.icons.automirrored.rounded.LiveHelp
import androidx.compose.material.icons.automirrored.rounded.Login
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.automirrored.rounded.ManageSearch
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.automirrored.rounded.NoteAdd
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.automirrored.rounded.PlaylistAddCheck
import androidx.compose.material.icons.automirrored.rounded.QueueMusic
import androidx.compose.material.icons.automirrored.rounded.Redo
import androidx.compose.material.icons.automirrored.rounded.Reply
import androidx.compose.material.icons.automirrored.rounded.ScheduleSend
import androidx.compose.material.icons.automirrored.rounded.RotateLeft
import androidx.compose.material.icons.automirrored.rounded.RotateRight
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.automirrored.rounded.ShowChart
import androidx.compose.material.icons.automirrored.rounded.StarHalf
import androidx.compose.material.icons.automirrored.rounded.StickyNote2
import androidx.compose.material.icons.automirrored.rounded.Subject
import androidx.compose.material.icons.automirrored.rounded.TrendingDown
import androidx.compose.material.icons.automirrored.rounded.TrendingFlat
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
    "abc" -> Icons.Rounded.Abc
    "ac_unit" -> Icons.Rounded.AcUnit
    "accessibility" -> Icons.Rounded.Accessibility
    "accessibility_new" -> Icons.Rounded.AccessibilityNew
    "account_balance" -> Icons.Rounded.AccountBalance
    "account_box" -> Icons.Rounded.AccountBox
    "account_circle" -> Icons.Rounded.AccountCircle
    "add" -> Icons.Rounded.Add
    "add_box" -> Icons.Rounded.AddBox
    "add_circle" -> Icons.Rounded.AddCircle
    "add_ic_call" -> Icons.Rounded.AddIcCall
    "add_link" -> Icons.Rounded.AddLink
    "add_photo_alternate" -> Icons.Rounded.AddPhotoAlternate
    "add_shopping_cart" -> Icons.Rounded.AddShoppingCart
    "add_to_queue" -> Icons.Rounded.AddToQueue
    "admin_panel_settings" -> Icons.Rounded.AdminPanelSettings
    "air" -> Icons.Rounded.Air
    "alarm" -> Icons.Rounded.Alarm
    "alarm_on" -> Icons.Rounded.AlarmOn
    "album" -> Icons.Rounded.Album
    "all_inbox" -> Icons.Rounded.AllInbox
    "all_inclusive" -> Icons.Rounded.AllInclusive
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
    "aspect_ratio" -> Icons.Rounded.AspectRatio
    "assignment" -> Icons.AutoMirrored.Rounded.Assignment
    "attach_file" -> Icons.Rounded.AttachFile
    "attach_money" -> Icons.Rounded.AttachMoney
    "auto_awesome" -> Icons.Rounded.AutoAwesome
    "auto_fix_high" -> Icons.Rounded.AutoFixHigh
    "auto_fix_normal" -> Icons.Rounded.AutoFixNormal
    "auto_stories" -> Icons.Rounded.AutoStories
    "backpack" -> Icons.Rounded.Backpack
    "backspace" -> Icons.AutoMirrored.Rounded.Backspace
    "badge" -> Icons.Rounded.Badge
    "balance" -> Icons.Rounded.Balance
    "bar_chart" -> Icons.Rounded.BarChart
    "bathtub" -> Icons.Rounded.Bathtub
    "battery_0_bar" -> Icons.Rounded.Battery0Bar
    "battery_2_bar" -> Icons.Rounded.Battery2Bar
    "battery_4_bar" -> Icons.Rounded.Battery4Bar
    "battery_6_bar" -> Icons.Rounded.Battery6Bar
    "battery_charging_full" -> Icons.Rounded.BatteryChargingFull
    "battery_full" -> Icons.Rounded.BatteryFull
    "beach_access" -> Icons.Rounded.BeachAccess
    "bed" -> Icons.Rounded.Bed
    "bedtime" -> Icons.Rounded.Bedtime
    "block" -> Icons.Rounded.Block
    "bolt" -> Icons.Rounded.Bolt
    "book" -> Icons.Rounded.Book
    "bookmark" -> Icons.Rounded.Bookmark
    "bookmark_border" -> Icons.Rounded.BookmarkBorder
    "bookmark_remove" -> Icons.Rounded.BookmarkRemove
    "border_color" -> Icons.Rounded.BorderColor
    "brush" -> Icons.Rounded.Brush
    "bug_report" -> Icons.Rounded.BugReport
    "build" -> Icons.Rounded.Build
    "cake" -> Icons.Rounded.Cake
    "calculate" -> Icons.Rounded.Calculate
    "calendar_month" -> Icons.Rounded.CalendarMonth
    "calendar_today" -> Icons.Rounded.CalendarToday
    "call" -> Icons.Rounded.Call
    "call_end" -> Icons.Rounded.CallEnd
    "call_made" -> Icons.AutoMirrored.Rounded.CallMade
    "call_merge" -> Icons.AutoMirrored.Rounded.CallMerge
    "call_received" -> Icons.AutoMirrored.Rounded.CallReceived
    "call_split" -> Icons.AutoMirrored.Rounded.CallSplit
    "camera" -> Icons.Rounded.Camera
    "cameraswitch" -> Icons.Rounded.Cameraswitch
    "campaign" -> Icons.Rounded.Campaign
    "cancel" -> Icons.Rounded.Cancel
    "card_giftcard" -> Icons.Rounded.CardGiftcard
    "casino" -> Icons.Rounded.Casino
    "cast" -> Icons.Rounded.Cast
    "cast_connected" -> Icons.Rounded.CastConnected
    "center_focus_strong" -> Icons.Rounded.CenterFocusStrong
    "center_focus_weak" -> Icons.Rounded.CenterFocusWeak
    "change_history" -> Icons.Rounded.ChangeHistory
    "chat" -> Icons.AutoMirrored.Rounded.Chat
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
    "cloud_done" -> Icons.Rounded.CloudDone
    "cloud_download" -> Icons.Rounded.CloudDownload
    "cloud_off" -> Icons.Rounded.CloudOff
    "cloud_sync" -> Icons.Rounded.CloudSync
    "cloud_upload" -> Icons.Rounded.CloudUpload
    "code" -> Icons.Rounded.Code
    "colorize" -> Icons.Rounded.Colorize
    "comment" -> Icons.AutoMirrored.Rounded.Comment
    "compare_arrows" -> Icons.AutoMirrored.Rounded.CompareArrows
    "confirmation_number" -> Icons.Rounded.ConfirmationNumber
    "content_copy" -> Icons.Rounded.ContentCopy
    "content_cut" -> Icons.Rounded.ContentCut
    "content_paste" -> Icons.Rounded.ContentPaste
    "contrast" -> Icons.Rounded.Contrast
    "create" -> Icons.Rounded.Create
    "create_new_folder" -> Icons.Rounded.CreateNewFolder
    "credit_card" -> Icons.Rounded.CreditCard
    "crop" -> Icons.Rounded.Crop
    "crop_landscape" -> Icons.Rounded.CropLandscape
    "crop_portrait" -> Icons.Rounded.CropPortrait
    "crop_rotate" -> Icons.Rounded.CropRotate
    "currency_pound" -> Icons.Rounded.CurrencyPound
    "currency_yen" -> Icons.Rounded.CurrencyYen
    "dark_mode" -> Icons.Rounded.DarkMode
    "data_array" -> Icons.Rounded.DataArray
    "data_object" -> Icons.Rounded.DataObject
    "delete" -> Icons.Rounded.Delete
    "delete_forever" -> Icons.Rounded.DeleteForever
    "description" -> Icons.Rounded.Description
    "desktop_access_disabled" -> Icons.Rounded.DesktopAccessDisabled
    "desktop_mac" -> Icons.Rounded.DesktopMac
    "desktop_windows" -> Icons.Rounded.DesktopWindows
    "devices" -> Icons.Rounded.Devices
    "dialpad" -> Icons.Rounded.Dialpad
    "diamond" -> Icons.Rounded.Diamond
    "directions_bike" -> Icons.AutoMirrored.Rounded.DirectionsBike
    "directions_boat" -> Icons.Rounded.DirectionsBoat
    "directions_bus" -> Icons.Rounded.DirectionsBus
    "directions_car" -> Icons.Rounded.DirectionsCar
    "directions_run" -> Icons.AutoMirrored.Rounded.DirectionsRun
    "directions_transit" -> Icons.Rounded.DirectionsTransit
    "directions_walk" -> Icons.AutoMirrored.Rounded.DirectionsWalk
    "disabled_by_default" -> Icons.Rounded.DisabledByDefault
    "dns" -> Icons.Rounded.Dns
    "do_not_touch" -> Icons.Rounded.DoNotTouch
    "dock" -> Icons.Rounded.Dock
    "document_scanner" -> Icons.Rounded.DocumentScanner
    "door_front" -> Icons.Rounded.DoorFront
    "download" -> Icons.Rounded.Download
    "drafts" -> Icons.Rounded.Drafts
    "drag_handle" -> Icons.Rounded.DragHandle
    "draw" -> Icons.Rounded.Draw
    "eco" -> Icons.Rounded.Eco
    "edit" -> Icons.Rounded.Edit
    "edit_note" -> Icons.Rounded.EditNote
    "edit_off" -> Icons.Rounded.EditOff
    "eject" -> Icons.Rounded.Eject
    "electric_car" -> Icons.Rounded.ElectricCar
    "electric_scooter" -> Icons.Rounded.ElectricScooter
    "emoji_events" -> Icons.Rounded.EmojiEvents
    "error" -> Icons.Rounded.Error
    "error_outline" -> Icons.Rounded.ErrorOutline
    "euro" -> Icons.Rounded.Euro
    "ev_station" -> Icons.Rounded.EvStation
    "event_available" -> Icons.Rounded.EventAvailable
    "event_busy" -> Icons.Rounded.EventBusy
    "exit_to_app" -> Icons.AutoMirrored.Rounded.ExitToApp
    "expand_less" -> Icons.Rounded.ExpandLess
    "expand_more" -> Icons.Rounded.ExpandMore
    "explore" -> Icons.Rounded.Explore
    "exposure" -> Icons.Rounded.Exposure
    "extension" -> Icons.Rounded.Extension
    "face" -> Icons.Rounded.Face
    "fact_check" -> Icons.AutoMirrored.Rounded.FactCheck
    "favorite" -> Icons.Rounded.Favorite
    "favorite_border" -> Icons.Rounded.FavoriteBorder
    "feedback" -> Icons.Rounded.Feedback
    "festival" -> Icons.Rounded.Festival
    "fiber_manual_record" -> Icons.Rounded.FiberManualRecord
    "file_download" -> Icons.Rounded.FileDownload
    "file_upload" -> Icons.Rounded.FileUpload
    "filter_7" -> Icons.Rounded.Filter7
    "filter_8" -> Icons.Rounded.Filter8
    "filter_9" -> Icons.Rounded.Filter9
    "filter_drama" -> Icons.Rounded.FilterDrama
    "filter_frames" -> Icons.Rounded.FilterFrames
    "filter_list" -> Icons.Rounded.FilterList
    "filter_none" -> Icons.Rounded.FilterNone
    "filter_vintage" -> Icons.Rounded.FilterVintage
    "find_in_page" -> Icons.Rounded.FindInPage
    "fingerprint" -> Icons.Rounded.Fingerprint
    "first_page" -> Icons.Rounded.FirstPage
    "fitness_center" -> Icons.Rounded.FitnessCenter
    "flag" -> Icons.Rounded.Flag
    "flash_off" -> Icons.Rounded.FlashOff
    "flashlight_off" -> Icons.Rounded.FlashlightOff
    "flashlight_on" -> Icons.Rounded.FlashlightOn
    "flight" -> Icons.Rounded.Flight
    "flight_land" -> Icons.Rounded.FlightLand
    "flight_takeoff" -> Icons.Rounded.FlightTakeoff
    "flip_camera_android" -> Icons.Rounded.FlipCameraAndroid
    "flutter_dash" -> Icons.Rounded.FlutterDash
    "folder" -> Icons.Rounded.Folder
    "folder_off" -> Icons.Rounded.FolderOff
    "folder_shared" -> Icons.Rounded.FolderShared
    "folder_special" -> Icons.Rounded.FolderSpecial
    "folder_zip" -> Icons.Rounded.FolderZip
    "format_align_center" -> Icons.Rounded.FormatAlignCenter
    "format_align_justify" -> Icons.Rounded.FormatAlignJustify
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
    "forward_10" -> Icons.Rounded.Forward10
    "forward_30" -> Icons.Rounded.Forward30
    "forward_to_inbox" -> Icons.AutoMirrored.Rounded.ForwardToInbox
    "front_hand" -> Icons.Rounded.FrontHand
    "fullscreen" -> Icons.Rounded.Fullscreen
    "fullscreen_exit" -> Icons.Rounded.FullscreenExit
    "functions" -> Icons.Rounded.Functions
    "gesture" -> Icons.Rounded.Gesture
    "gpp_bad" -> Icons.Rounded.GppBad
    "gpp_maybe" -> Icons.Rounded.GppMaybe
    "gps_fixed" -> Icons.Rounded.GpsFixed
    "grain" -> Icons.Rounded.Grain
    "graphic_eq" -> Icons.Rounded.GraphicEq
    "grid_on" -> Icons.Rounded.GridOn
    "grid_view" -> Icons.Rounded.GridView
    "group" -> Icons.Rounded.Group
    "group_off" -> Icons.Rounded.GroupOff
    "groups" -> Icons.Rounded.Groups
    "headphones" -> Icons.Rounded.Headphones
    "healing" -> Icons.Rounded.Healing
    "heart_broken" -> Icons.Rounded.HeartBroken
    "height" -> Icons.Rounded.Height
    "help" -> Icons.AutoMirrored.Rounded.Help
    "help_center" -> Icons.AutoMirrored.Rounded.HelpCenter
    "help_outline" -> Icons.AutoMirrored.Rounded.HelpOutline
    "hexagon" -> Icons.Rounded.Hexagon
    "history" -> Icons.Rounded.History
    "home" -> Icons.Rounded.Home
    "horizontal_split" -> Icons.Rounded.HorizontalSplit
    "hourglass_bottom" -> Icons.Rounded.HourglassBottom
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
    "keyboard_capslock" -> Icons.Rounded.KeyboardCapslock
    "keyboard_command_key" -> Icons.Rounded.KeyboardCommandKey
    "keyboard_control_key" -> Icons.Rounded.KeyboardControlKey
    "keyboard_double_arrow_down" -> Icons.Rounded.KeyboardDoubleArrowDown
    "keyboard_double_arrow_left" -> Icons.Rounded.KeyboardDoubleArrowLeft
    "keyboard_double_arrow_right" -> Icons.Rounded.KeyboardDoubleArrowRight
    "keyboard_double_arrow_up" -> Icons.Rounded.KeyboardDoubleArrowUp
    "keyboard_hide" -> Icons.Rounded.KeyboardHide
    "keyboard_option_key" -> Icons.Rounded.KeyboardOptionKey
    "keyboard_return" -> Icons.AutoMirrored.Rounded.KeyboardReturn
    "label" -> Icons.AutoMirrored.Rounded.Label
    "label_off" -> Icons.AutoMirrored.Rounded.LabelOff
    "lan" -> Icons.Rounded.Lan
    "landscape" -> Icons.Rounded.Landscape
    "language" -> Icons.Rounded.Language
    "laptop" -> Icons.Rounded.Laptop
    "last_page" -> Icons.AutoMirrored.Rounded.LastPage
    "layers" -> Icons.Rounded.Layers
    "lens" -> Icons.Rounded.Lens
    "library_add" -> Icons.Rounded.LibraryAdd
    "library_books" -> Icons.AutoMirrored.Rounded.LibraryBooks
    "light" -> Icons.Rounded.Light
    "light_mode" -> Icons.Rounded.LightMode
    "lightbulb" -> Icons.Rounded.Lightbulb
    "link" -> Icons.Rounded.Link
    "list_alt" -> Icons.AutoMirrored.Rounded.ListAlt
    "live_help" -> Icons.AutoMirrored.Rounded.LiveHelp
    "local_cafe" -> Icons.Rounded.LocalCafe
    "local_fire_department" -> Icons.Rounded.LocalFireDepartment
    "local_gas_station" -> Icons.Rounded.LocalGasStation
    "local_parking" -> Icons.Rounded.LocalParking
    "local_shipping" -> Icons.Rounded.LocalShipping
    "location_off" -> Icons.Rounded.LocationOff
    "location_searching" -> Icons.Rounded.LocationSearching
    "lock" -> Icons.Rounded.Lock
    "lock_open" -> Icons.Rounded.LockOpen
    "login" -> Icons.AutoMirrored.Rounded.Login
    "logout" -> Icons.AutoMirrored.Rounded.Logout
    "looks_3" -> Icons.Rounded.Looks3
    "looks_4" -> Icons.Rounded.Looks4
    "looks_5" -> Icons.Rounded.Looks5
    "looks_6" -> Icons.Rounded.Looks6
    "looks_one" -> Icons.Rounded.LooksOne
    "looks_two" -> Icons.Rounded.LooksTwo
    "luggage" -> Icons.Rounded.Luggage
    "macro_off" -> Icons.Rounded.MacroOff
    "mail" -> Icons.Rounded.Mail
    "manage_accounts" -> Icons.Rounded.ManageAccounts
    "manage_search" -> Icons.AutoMirrored.Rounded.ManageSearch
    "map" -> Icons.Rounded.Map
    "mark_chat_read" -> Icons.Rounded.MarkChatRead
    "mark_chat_unread" -> Icons.Rounded.MarkChatUnread
    "mark_email_unread" -> Icons.Rounded.MarkEmailUnread
    "medical_services" -> Icons.Rounded.MedicalServices
    "medication" -> Icons.Rounded.Medication
    "meeting_room" -> Icons.Rounded.MeetingRoom
    "memory" -> Icons.Rounded.Memory
    "menu" -> Icons.Rounded.Menu
    "menu_book" -> Icons.AutoMirrored.Rounded.MenuBook
    "mic" -> Icons.Rounded.Mic
    "mic_off" -> Icons.Rounded.MicOff
    "military_tech" -> Icons.Rounded.MilitaryTech
    "mode_fan_off" -> Icons.Rounded.ModeFanOff
    "monitor_heart" -> Icons.Rounded.MonitorHeart
    "more_horiz" -> Icons.Rounded.MoreHoriz
    "more_vert" -> Icons.Rounded.MoreVert
    "motion_photos_on" -> Icons.Rounded.MotionPhotosOn
    "mouse" -> Icons.Rounded.Mouse
    "move_to_inbox" -> Icons.Rounded.MoveToInbox
    "movie" -> Icons.Rounded.Movie
    "music_note" -> Icons.Rounded.MusicNote
    "navigation" -> Icons.Rounded.Navigation
    "near_me" -> Icons.Rounded.NearMe
    "newspaper" -> Icons.Rounded.Newspaper
    "nights_stay" -> Icons.Rounded.NightsStay
    "north" -> Icons.Rounded.North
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
    "park" -> Icons.Rounded.Park
    "pause" -> Icons.Rounded.Pause
    "pause_circle" -> Icons.Rounded.PauseCircle
    "pause_presentation" -> Icons.Rounded.PausePresentation
    "payments" -> Icons.Rounded.Payments
    "pentagon" -> Icons.Rounded.Pentagon
    "people" -> Icons.Rounded.People
    "percent" -> Icons.Rounded.Percent
    "person" -> Icons.Rounded.Person
    "person_add" -> Icons.Rounded.PersonAdd
    "person_off" -> Icons.Rounded.PersonOff
    "person_remove" -> Icons.Rounded.PersonRemove
    "person_search" -> Icons.Rounded.PersonSearch
    "pets" -> Icons.Rounded.Pets
    "phone_in_talk" -> Icons.Rounded.PhoneInTalk
    "phonelink_erase" -> Icons.Rounded.PhonelinkErase
    "photo_camera" -> Icons.Rounded.PhotoCamera
    "photo_library" -> Icons.Rounded.PhotoLibrary
    "piano" -> Icons.Rounded.Piano
    "picture_in_picture" -> Icons.Rounded.PictureInPicture
    "picture_in_picture_alt" -> Icons.Rounded.PictureInPictureAlt
    "pie_chart" -> Icons.Rounded.PieChart
    "pin" -> Icons.Rounded.Pin
    "place" -> Icons.Rounded.Place
    "play_arrow" -> Icons.Rounded.PlayArrow
    "play_circle" -> Icons.Rounded.PlayCircle
    "playlist_add_check" -> Icons.AutoMirrored.Rounded.PlaylistAddCheck
    "podcasts" -> Icons.Rounded.Podcasts
    "post_add" -> Icons.Rounded.PostAdd
    "power" -> Icons.Rounded.Power
    "power_settings_new" -> Icons.Rounded.PowerSettingsNew
    "present_to_all" -> Icons.Rounded.PresentToAll
    "print" -> Icons.Rounded.Print
    "psychology" -> Icons.Rounded.Psychology
    "public" -> Icons.Rounded.Public
    "push_pin" -> Icons.Rounded.PushPin
    "qr_code" -> Icons.Rounded.QrCode
    "qr_code_scanner" -> Icons.Rounded.QrCodeScanner
    "queue_music" -> Icons.AutoMirrored.Rounded.QueueMusic
    "radio" -> Icons.Rounded.Radio
    "radio_button_unchecked" -> Icons.Rounded.RadioButtonUnchecked
    "receipt" -> Icons.Rounded.Receipt
    "recent_actors" -> Icons.Rounded.RecentActors
    "record_voice_over" -> Icons.Rounded.RecordVoiceOver
    "redo" -> Icons.AutoMirrored.Rounded.Redo
    "refresh" -> Icons.Rounded.Refresh
    "remove" -> Icons.Rounded.Remove
    "remove_circle" -> Icons.Rounded.RemoveCircle
    "remove_shopping_cart" -> Icons.Rounded.RemoveShoppingCart
    "repeat" -> Icons.Rounded.Repeat
    "repeat_one" -> Icons.Rounded.RepeatOne
    "replay" -> Icons.Rounded.Replay
    "replay_10" -> Icons.Rounded.Replay10
    "replay_30" -> Icons.Rounded.Replay30
    "reply" -> Icons.AutoMirrored.Rounded.Reply
    "report" -> Icons.Rounded.Report
    "restaurant" -> Icons.Rounded.Restaurant
    "rotate_left" -> Icons.AutoMirrored.Rounded.RotateLeft
    "rotate_right" -> Icons.AutoMirrored.Rounded.RotateRight
    "router" -> Icons.Rounded.Router
    "save" -> Icons.Rounded.Save
    "scanner" -> Icons.Rounded.Scanner
    "scatter_plot" -> Icons.Rounded.ScatterPlot
    "schedule" -> Icons.Rounded.Schedule
    "schedule_send" -> Icons.AutoMirrored.Rounded.ScheduleSend
    "school" -> Icons.Rounded.School
    "science" -> Icons.Rounded.Science
    "screen_lock_rotation" -> Icons.Rounded.ScreenLockRotation
    "search" -> Icons.Rounded.Search
    "security" -> Icons.Rounded.Security
    "select_all" -> Icons.Rounded.SelectAll
    "self_improvement" -> Icons.Rounded.SelfImprovement
    "sell" -> Icons.Rounded.Sell
    "send" -> Icons.AutoMirrored.Rounded.Send
    "sentiment_satisfied" -> Icons.Rounded.SentimentSatisfied
    "set_meal" -> Icons.Rounded.SetMeal
    "settings" -> Icons.Rounded.Settings
    "settings_applications" -> Icons.Rounded.SettingsApplications
    "settings_backup_restore" -> Icons.Rounded.SettingsBackupRestore
    "share" -> Icons.Rounded.Share
    "shield" -> Icons.Rounded.Shield
    "shopping_bag" -> Icons.Rounded.ShoppingBag
    "shopping_basket" -> Icons.Rounded.ShoppingBasket
    "shopping_cart" -> Icons.Rounded.ShoppingCart
    "show_chart" -> Icons.AutoMirrored.Rounded.ShowChart
    "shuffle" -> Icons.Rounded.Shuffle
    "signal_cellular_alt" -> Icons.Rounded.SignalCellularAlt
    "signal_wifi_off" -> Icons.Rounded.SignalWifiOff
    "signpost" -> Icons.Rounded.Signpost
    "sim_card" -> Icons.Rounded.SimCard
    "skip_next" -> Icons.Rounded.SkipNext
    "skip_previous" -> Icons.Rounded.SkipPrevious
    "smart_display" -> Icons.Rounded.SmartDisplay
    "smartphone" -> Icons.Rounded.Smartphone
    "sms" -> Icons.Rounded.Sms
    "south_east" -> Icons.Rounded.SouthEast
    "south_west" -> Icons.Rounded.SouthWest
    "space_bar" -> Icons.Rounded.SpaceBar
    "speaker" -> Icons.Rounded.Speaker
    "speed" -> Icons.Rounded.Speed
    "splitscreen" -> Icons.Rounded.Splitscreen
    "sports" -> Icons.Rounded.Sports
    "sports_baseball" -> Icons.Rounded.SportsBaseball
    "sports_basketball" -> Icons.Rounded.SportsBasketball
    "sports_esports" -> Icons.Rounded.SportsEsports
    "sports_football" -> Icons.Rounded.SportsFootball
    "sports_soccer" -> Icons.Rounded.SportsSoccer
    "sports_tennis" -> Icons.Rounded.SportsTennis
    "star" -> Icons.Rounded.Star
    "star_border" -> Icons.Rounded.StarBorder
    "star_half" -> Icons.AutoMirrored.Rounded.StarHalf
    "sticky_note_2" -> Icons.AutoMirrored.Rounded.StickyNote2
    "stop" -> Icons.Rounded.Stop
    "stop_circle" -> Icons.Rounded.StopCircle
    "storage" -> Icons.Rounded.Storage
    "storefront" -> Icons.Rounded.Storefront
    "straighten" -> Icons.Rounded.Straighten
    "strikethrough_s" -> Icons.Rounded.StrikethroughS
    "subject" -> Icons.AutoMirrored.Rounded.Subject
    "subtitles" -> Icons.Rounded.Subtitles
    "swap_horiz" -> Icons.Rounded.SwapHoriz
    "swap_vert" -> Icons.Rounded.SwapVert
    "sync" -> Icons.Rounded.Sync
    "sync_alt" -> Icons.Rounded.SyncAlt
    "table_chart" -> Icons.Rounded.TableChart
    "table_view" -> Icons.Rounded.TableView
    "tablet" -> Icons.Rounded.Tablet
    "tag" -> Icons.Rounded.Tag
    "terminal" -> Icons.Rounded.Terminal
    "text_fields" -> Icons.Rounded.TextFields
    "theater_comedy" -> Icons.Rounded.TheaterComedy
    "thermostat" -> Icons.Rounded.Thermostat
    "thumb_down" -> Icons.Rounded.ThumbDown
    "thumb_up" -> Icons.Rounded.ThumbUp
    "thunderstorm" -> Icons.Rounded.Thunderstorm
    "timeline" -> Icons.Rounded.Timeline
    "celebration" -> Icons.Rounded.Celebration
    "fast_forward" -> Icons.Rounded.FastForward
    "fast_rewind" -> Icons.Rounded.FastRewind
    "subdirectory_arrow_left" -> Icons.AutoMirrored.Rounded.ArrowBack
    "subdirectory_arrow_right" -> Icons.AutoMirrored.Rounded.ArrowForward
    "sync_problem" -> Icons.Rounded.SyncProblem
    "track_changes" -> Icons.Rounded.TrackChanges
    "timer" -> Icons.Rounded.Timer
    "tornado" -> Icons.Rounded.Tornado
    "touch_app" -> Icons.Rounded.TouchApp
    "tour" -> Icons.Rounded.Tour
    "transform" -> Icons.Rounded.Transform
    "trending_down" -> Icons.AutoMirrored.Rounded.TrendingDown
    "trending_flat" -> Icons.AutoMirrored.Rounded.TrendingFlat
    "tty" -> Icons.Rounded.Tty
    "tune" -> Icons.Rounded.Tune
    "tv" -> Icons.Rounded.Tv
    "u_turn_left" -> Icons.Rounded.UTurnLeft
    "u_turn_right" -> Icons.Rounded.UTurnRight
    "umbrella" -> Icons.Rounded.Umbrella
    "undo" -> Icons.AutoMirrored.Rounded.Undo
    "unfold_more" -> Icons.Rounded.UnfoldMore
    "update" -> Icons.Rounded.Update
    "upload" -> Icons.Rounded.Upload
    "upload_file" -> Icons.Rounded.UploadFile
    "usb" -> Icons.Rounded.Usb
    "vaccines" -> Icons.Rounded.Vaccines
    "verified" -> Icons.Rounded.Verified
    "verified_user" -> Icons.Rounded.VerifiedUser
    "vertical_split" -> Icons.Rounded.VerticalSplit
    "video_call" -> Icons.Rounded.VideoCall
    "video_chat" -> Icons.Rounded.VideoChat
    "videocam" -> Icons.Rounded.Videocam
    "videocam_off" -> Icons.Rounded.VideocamOff
    "view_agenda" -> Icons.Rounded.ViewAgenda
    "view_column" -> Icons.Rounded.ViewColumn
    "view_in_ar" -> Icons.Rounded.ViewInAr
    "view_sidebar" -> Icons.AutoMirrored.Rounded.ViewSidebar
    "view_stream" -> Icons.Rounded.ViewStream
    "visibility" -> Icons.Rounded.Visibility
    "visibility_off" -> Icons.Rounded.VisibilityOff
    "voicemail" -> Icons.Rounded.Voicemail
    "volume_down" -> Icons.AutoMirrored.Rounded.VolumeDown
    "volume_off" -> Icons.AutoMirrored.Rounded.VolumeOff
    "volume_up" -> Icons.AutoMirrored.Rounded.VolumeUp
    "vpn_key" -> Icons.Rounded.VpnKey
    "vpn_lock" -> Icons.Rounded.VpnLock
    "wallet" -> Icons.Rounded.Wallet
    "warning" -> Icons.Rounded.Warning
    "watch" -> Icons.Rounded.Watch
    "water_drop" -> Icons.Rounded.WaterDrop
    "waving_hand" -> Icons.Rounded.WavingHand
    "wb_cloudy" -> Icons.Rounded.WbCloudy
    "wb_sunny" -> Icons.Rounded.WbSunny
    "wb_twilight" -> Icons.Rounded.WbTwilight
    "web" -> Icons.Rounded.Web
    "web_asset" -> Icons.Rounded.WebAsset
    "weekend" -> Icons.Rounded.Weekend
    "wifi" -> Icons.Rounded.Wifi
    "wifi_off" -> Icons.Rounded.WifiOff
    "wifi_tethering_error" -> Icons.Rounded.WifiTetheringError
    "wine_bar" -> Icons.Rounded.WineBar
    "work" -> Icons.Rounded.Work
    "workspace_premium" -> Icons.Rounded.WorkspacePremium
    "workspaces" -> Icons.Rounded.Workspaces
    "zoom_in" -> Icons.Rounded.ZoomIn
    "zoom_out" -> Icons.Rounded.ZoomOut
    else -> Icons.AutoMirrored.Rounded.HelpOutline
}
