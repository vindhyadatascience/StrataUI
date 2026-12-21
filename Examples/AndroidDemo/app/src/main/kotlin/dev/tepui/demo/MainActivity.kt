package dev.tepui.demo

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.KeyboardShortcutGroup
import android.view.Menu
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Menu as MenuIcon
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExtendedFloatingActionButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import dev.tepui.android.TepComposeHost
import dev.tepui.android.TepJniBridge
import dev.tepui.android.TepStore
import dev.tepui.android.buildAndroidKeyboardShortcutGroups

internal data class DemoScenario(
    val title: String,
    val subtitle: String,
    val factory: String,
)

internal val TepDemoScenarios = listOf(
    DemoScenario("Showcase", "Multi-tab overview, controls, shapes & Canvas", "tepui_demo_create_android_showcase_session"),
    DemoScenario("Counter", "Minimal reactive Swift state demo", "tepui_demo_create_android_session"),
    DemoScenario("Layout", "VStack, HStack, ZStack, Menu & gestures", "tepui_demo_create_android_layout_session"),
    DemoScenario("Spacer & Frame", "Alignment, spacers, fixed frames & safe area", "tepui_demo_create_android_spacer_session"),
    DemoScenario("Presentations", "Sheet, Alert, ConfirmationDialog & Popover", "tepui_demo_create_android_presentation_session"),
    DemoScenario("Grid & LazyGrid", "2D Grid, LazyVGrid & LazyHGrid", "tepui_demo_create_android_grid_session"),
    DemoScenario("Search", "Searchable list with live filtering", "tepui_demo_create_android_search_session"),
    DemoScenario("Split View", "Adaptive NavigationSplitView sidebar & detail", "tepui_demo_create_android_split_session"),
    DemoScenario("Navigation", "NavigationStack push/pop & typed paths", "tepui_demo_create_android_navigation_session"),
    DemoScenario("Theme", "Semantic colors, typography & Dark Mode", "tepui_demo_create_android_theme_session"),
    DemoScenario("Unavailable", "ContentUnavailableView empty & search states", "tepui_demo_create_android_unavailable_session"),
    DemoScenario("Decorations", "Gradients, shadows, circles & borders", "tepui_demo_create_android_decor_session"),
    DemoScenario("SF Symbols", "Semantic SF Symbols mapped to Material Icons", "tepui_demo_create_android_symbols_session"),
    DemoScenario("Toolbar", "Top app bar & placement toolbar items", "tepui_demo_create_android_toolbar_session"),
    DemoScenario("Accessibility", "Labels, hints, values & hidden elements", "tepui_demo_create_android_a11y_session"),
    DemoScenario("Commands", "Menus, sections & keyboard shortcuts", "tepui_demo_create_android_commands_session"),
    DemoScenario("Styles", "Button, TextField & control style variants", "tepui_demo_create_android_styles_session"),
    DemoScenario("Motion & DnD", "Animations, transitions & drag-and-drop", "tepui_demo_create_android_motion_session"),
    DemoScenario("Table", "Virtualized 1,000-row sortable multi-column Table", "tepui_demo_create_android_table_session"),
    DemoScenario("Drop-In SwiftUI", "Unmodified `import SwiftUI` DropInSampleView", "tepui_demo_create_android_dropin_session"),
    DemoScenario("Modern SwiftUI", "Chained fill+stroke, lineSpacing, Optional & iOS 18 sections", "tepui_demo_create_android_modern_session"),
    DemoScenario("Controls", "Slider, Stepper, ProgressView styles, Gauge, Pickers, GroupBox & DisclosureGroup", "tepui_demo_create_android_controls_session"),
    DemoScenario("Drawing & Effects", "Canvas, Radial/Angular/Mesh gradients, glass, blur & layout modifiers", "tepui_demo_create_android_drawing_session"),
    DemoScenario("Gestures & Lifecycle", "Drag, Magnification, Tap, @Observable, @Namespace, @FocusState & TimelineView", "tepui_demo_create_android_gestures_session"),
    DemoScenario("State & Data Flow", "@StateObject, @ObservedObject, @EnvironmentObject, @SceneStorage, @FocusedValue & ToggleStyle", "tepui_demo_create_android_stateflow_session"),
    DemoScenario("Containers & Splits", "HSplitView/VSplitView, OutlineGroup, AnyLayout, Inspector, FullScreenCover & TabSection", "tepui_demo_create_android_containers_session"),
    DemoScenario("Scenes & Media", "Window, Settings, DocumentGroup, MenuBarExtra, MultiDatePicker, AsyncImage & Animators", "tepui_demo_create_android_scenes_session"),
)

internal const val DefaultDemoSessionFactory = "tepui_demo_create_android_showcase_session"

/**
 * Retains the live Swift session and Compose [TepStore] across Activity configuration changes
 * and recreation, tearing down the native session cleanly only in [onCleared].
 */
class TepSessionViewModel : ViewModel() {
    var store by mutableStateOf(TepStore())
        private set

    var bridge by mutableStateOf<TepJniBridge?>(null)
        private set

    var activeFactory by mutableStateOf<String?>(null)
        private set

    fun ensureSession(factoryName: String) {
        if (bridge != null && activeFactory == factoryName) {
            return
        }
        switchSession(factoryName)
    }

    fun switchSession(factoryName: String) {
        TepJniBridge.loadNativeLibraries("TepApp")
        bridge?.destroy()
        bridge = null

        val nextStore = TepStore()
        val sessionId = TepJniBridge.createSession(factoryName)
        val nextBridge = TepJniBridge(sessionId, nextStore)
        nextBridge.syncInitialTree()

        store = nextStore
        bridge = nextBridge
        activeFactory = factoryName
    }

    override fun onCleared() {
        bridge?.destroy()
        bridge = null
        activeFactory = null
        super.onCleared()
    }
}

/**
 * Live Android Jetpack Compose Material 3 host running Swift's multi-screen `TepShowcaseView`
 * (or any `tepui_demo_create_android_*` scenario via `--es session <factory>` or the in-app
 * scenario switcher) compiled into `libTepApp.so` with zero app-specific C/C++ JNI glue.
 */
class MainActivity : ComponentActivity() {
    private lateinit var sessionViewModel: TepSessionViewModel
    private var explicitSessionMode by mutableStateOf(false)

    @OptIn(ExperimentalMaterial3Api::class)
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)

        sessionViewModel = ViewModelProvider(this)[TepSessionViewModel::class.java]
        applyIntentSession(intent, forceSwitch = false)

        setContent {
            val darkTheme = isSystemInDarkTheme()
            val colorScheme = when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> {
                    if (darkTheme) dynamicDarkColorScheme(this) else dynamicLightColorScheme(this)
                }
                darkTheme -> darkColorScheme()
                else -> lightColorScheme()
            }

            var showScenarioSheet by remember { mutableStateOf(false) }

            MaterialTheme(colorScheme = colorScheme) {
                Surface(
                    modifier = Modifier.fillMaxSize(),
                    color = MaterialTheme.colorScheme.background,
                ) {
                    Box(
                        modifier = Modifier.fillMaxSize(),
                    ) {
                        val activeBridge = sessionViewModel.bridge
                        if (activeBridge != null) {
                            TepComposeHost(
                                store = sessionViewModel.store,
                                bridge = activeBridge,
                                modifier = Modifier.fillMaxSize(),
                            )
                        }

                        if (!explicitSessionMode) {
                            ExtendedFloatingActionButton(
                                onClick = { showScenarioSheet = true },
                                icon = { Icon(Icons.Rounded.MenuIcon, contentDescription = null) },
                                text = { Text("Demos") },
                                modifier = Modifier
                                    .align(Alignment.BottomEnd)
                                    .navigationBarsPadding()
                                    .imePadding()
                                    .padding(end = 16.dp, bottom = 80.dp),
                                containerColor = MaterialTheme.colorScheme.secondaryContainer,
                                contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
                            )
                        }

                        if (showScenarioSheet) {
                            ModalBottomSheet(
                                onDismissRequest = { showScenarioSheet = false },
                            ) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(bottom = 24.dp),
                                ) {
                                    Text(
                                        text = "TepUI Android Scenarios",
                                        style = MaterialTheme.typography.titleMedium,
                                        modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp),
                                    )
                                    HorizontalDivider()
                                    LazyColumn(modifier = Modifier.fillMaxWidth()) {
                                        items(TepDemoScenarios, key = { it.factory }) { scenario ->
                                            val isSelected = sessionViewModel.activeFactory == scenario.factory
                                            ListItem(
                                                headlineContent = {
                                                    Text(
                                                        text = if (isSelected) "${scenario.title} (Active)" else scenario.title,
                                                        color = if (isSelected) {
                                                            MaterialTheme.colorScheme.primary
                                                        } else {
                                                            MaterialTheme.colorScheme.onSurface
                                                        },
                                                    )
                                                },
                                                supportingContent = { Text(scenario.subtitle) },
                                                modifier = Modifier.clickable {
                                                    showScenarioSheet = false
                                                    sessionViewModel.switchSession(scenario.factory)
                                                },
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        applyIntentSession(intent, forceSwitch = true)
    }

    override fun onProvideKeyboardShortcuts(
        data: MutableList<KeyboardShortcutGroup>?,
        menu: Menu?,
        deviceId: Int,
    ) {
        super.onProvideKeyboardShortcuts(data, menu, deviceId)
        if (::sessionViewModel.isInitialized) {
            data?.addAll(buildAndroidKeyboardShortcutGroups(sessionViewModel.store))
        }
    }

    private fun applyIntentSession(intent: Intent?, forceSwitch: Boolean) {
        val explicitFactory = intent?.getStringExtra("session")?.takeIf { it.isNotBlank() }
        explicitSessionMode = explicitFactory != null
        val targetFactory = explicitFactory ?: sessionViewModel.activeFactory ?: DefaultDemoSessionFactory
        if (forceSwitch && explicitFactory != null) {
            sessionViewModel.switchSession(targetFactory)
        } else {
            sessionViewModel.ensureSession(targetFactory)
        }
    }
}
