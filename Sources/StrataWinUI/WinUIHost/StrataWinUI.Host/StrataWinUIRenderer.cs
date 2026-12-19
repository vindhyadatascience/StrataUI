using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using Microsoft.UI.Xaml.Shapes;
using StrataWinUI.Core;
using System.IO;
using System.Text.Json;
using Windows.Foundation;
using Windows.System;
using Windows.UI;
using Windows.UI.Text;

namespace StrataWinUI.Host;

/// <summary>
/// Imperative WinUI 3 (`Microsoft.UI.Xaml.Controls`) renderer subscribed to a [StrataWinUIStore].
/// Patches only mutated live UIElements while preserving focus, scroll position, and native Fluent animations.
/// </summary>
public sealed class StrataWinUIRenderer
{
    private readonly StrataWinUIStore _store;
    private readonly IStrataWinUIEventSink _events;
    private readonly Dictionary<ulong, UIElement> _elements = new();
    private bool _isApplyingProperties;

    public event Action<UIElement?>? RootElementChanged;

    public StrataWinUIRenderer(StrataWinUIStore store, IStrataWinUIEventSink events)
    {
        _store = store;
        _events = events;

        _store.NodeCreated += OnNodeCreated;
        _store.NodeUpdated += OnNodeUpdated;
        _store.NodeDestroyed += OnNodeDestroyed;
        _store.ChildrenChanged += OnChildrenChanged;
        _store.RootChanged += OnRootChanged;
    }

    public UIElement? CurrentRootElement =>
        _store.RootHandle is ulong root && _elements.TryGetValue(root, out var el) ? el : null;

    private void OnNodeCreated(StrataWinUIWidgetNode node)
    {
        var element = CreateNativeElement(node);
        _elements[node.Handle] = element;
        ApplyProperties(node, element);
    }

    private void OnNodeUpdated(StrataWinUIWidgetNode node)
    {
        if (_elements.TryGetValue(node.Handle, out var element))
        {
            ApplyProperties(node, element);
        }
    }

    private void OnNodeDestroyed(ulong handle)
    {
        _elements.Remove(handle);
    }

    private void OnChildrenChanged(ulong parentHandle, IReadOnlyList<ulong> childHandles)
    {
        if (!_elements.TryGetValue(parentHandle, out var parentEl) ||
            !_store.Nodes.TryGetValue(parentHandle, out var parentNode))
        {
            return;
        }

        var childElements = new List<UIElement>(childHandles.Count);
        foreach (var childId in childHandles)
        {
            if (_elements.TryGetValue(childId, out var childEl))
            {
                childElements.Add(childEl);
            }
        }

        switch (parentEl)
        {
            case Panel panel:
                panel.Children.Clear();
                if (parentNode.Kind == "navigationStack" && parentNode.CanGoBack)
                {
                    var backBtn = new Button
                    {
                        Content = new FontIcon
                        {
                            FontFamily = new FontFamily("Segoe Fluent Icons"),
                            Glyph = "\uE72B",
                        },
                    };
                    backBtn.Click += (_, _) => _events.SendClick(parentHandle);
                    panel.Children.Add(backBtn);
                }
                else if (parentNode.Kind == "tabView" && parentNode.Options is { Count: > 0 } tabTitles)
                {
                    var tabBar = new StackPanel
                    {
                        Orientation = Orientation.Horizontal,
                        Spacing = 6,
                    };
                    for (var i = 0; i < tabTitles.Count; i++)
                    {
                        var idx = i;
                        var tabBtn = new Button { Content = tabTitles[i] };
                        tabBtn.Click += (_, _) => _events.SendSelectionChanged(parentHandle, idx);
                        tabBar.Children.Add(tabBtn);
                    }
                    panel.Children.Add(tabBar);
                }
                foreach (var child in childElements)
                {
                    panel.Children.Add(child);
                }
                break;

            case ScrollViewer scroller:
                scroller.Content = childElements.FirstOrDefault();
                break;

            case Border border:
                border.Child = childElements.FirstOrDefault();
                break;

            case Expander expander:
                expander.Content = childElements.FirstOrDefault();
                break;

            case NavigationView navView:
                if (childElements.Count > 0)
                {
                    navView.PaneCustomContent = childElements[0];
                }
                if (childElements.Count > 1)
                {
                    navView.Content = childElements[1];
                }
                break;

            case DropDownButton menuBtn:
            {
                var hasCustomLabel = string.IsNullOrEmpty(parentNode.Title) && childElements.Count >= 2;
                var itemCount = hasCustomLabel ? childElements.Count - 1 : childElements.Count;
                if (hasCustomLabel)
                {
                    menuBtn.Content = childElements[^1];
                }
                if (itemCount > 0)
                {
                    var itemsPanel = new StackPanel { Orientation = Orientation.Vertical, Spacing = 4 };
                    for (var i = 0; i < itemCount; i++)
                    {
                        itemsPanel.Children.Add(childElements[i]);
                    }
                    menuBtn.Flyout = new Flyout { Content = itemsPanel };
                }
                break;
            }

            case ContentControl contentControl when childElements.Count > 0:
                contentControl.Content = childElements[0];
                break;
        }
    }

    private void OnRootChanged(ulong? rootHandle)
    {
        RootElementChanged?.Invoke(CurrentRootElement);
    }

    private UIElement CreateNativeElement(StrataWinUIWidgetNode node)
    {
        var handle = node.Handle;
        switch (node.Kind)
        {
            case "text":
                return new TextBlock();

            case "button":
            case "navigationLink":
            {
                var btn = new Button();
                btn.Click += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendClick(handle);
                };
                return btn;
            }

            case "toggle":
            {
                var toggle = new ToggleSwitch();
                toggle.Toggled += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, toggle.IsOn);
                };
                return toggle;
            }

            case "textField":
            case "textEditor":
            {
                var box = new TextBox { AcceptsReturn = node.Kind == "textEditor" };
                box.TextChanged += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendTextChanged(handle, box.Text);
                };
                box.GotFocus += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendFocusChanged(handle, true);
                };
                box.LostFocus += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendFocusChanged(handle, false);
                };
                if (node.Kind == "textField")
                {
                    box.KeyDown += (_, e) =>
                    {
                        if (!_isApplyingProperties && e.Key == VirtualKey.Enter)
                        {
                            _events.SendClick(handle);
                        }
                    };
                }
                return box;
            }

            case "secureField":
            {
                var pwd = new PasswordBox();
                pwd.PasswordChanged += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendTextChanged(handle, pwd.Password);
                };
                pwd.GotFocus += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendFocusChanged(handle, true);
                };
                pwd.LostFocus += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendFocusChanged(handle, false);
                };
                return pwd;
            }

            case "slider":
            {
                var slider = new Slider();
                slider.ValueChanged += (_, e) =>
                {
                    if (!_isApplyingProperties) _events.SendDoubleChanged(handle, e.NewValue);
                };
                return slider;
            }

            case "stepper":
            {
                var num = new NumberBox { SpinButtonPlacementMode = NumberBoxSpinButtonPlacementMode.Inline };
                num.ValueChanged += (_, e) =>
                {
                    if (!_isApplyingProperties && !double.IsNaN(e.NewValue))
                    {
                        _events.SendDoubleChanged(handle, e.NewValue);
                    }
                };
                return num;
            }

            case "link":
                return new HyperlinkButton();

            case "image":
                if (!string.IsNullOrEmpty(node.ImageDataBase64))
                {
                    return new Microsoft.UI.Xaml.Controls.Image { Stretch = Stretch.Uniform };
                }
                return new FontIcon { FontFamily = new FontFamily("Segoe Fluent Icons") };

            case "menu":
                return new DropDownButton();

            case "picker":
            {
                var combo = new ComboBox();
                combo.SelectionChanged += (_, _) =>
                {
                    if (!_isApplyingProperties && combo.SelectedIndex >= 0)
                    {
                        _events.SendSelectionChanged(handle, combo.SelectedIndex);
                    }
                };
                return combo;
            }

            case "searchBar":
            {
                var search = new AutoSuggestBox { QueryIcon = new SymbolIcon(Symbol.Find) };
                search.TextChanged += (_, e) =>
                {
                    if (!_isApplyingProperties && e.Reason == AutoSuggestionBoxTextChangeReason.UserInput)
                    {
                        _events.SendTextChanged(handle, search.Text);
                    }
                };
                return search;
            }

            case "datePicker":
            {
                var dp = new CalendarDatePicker();
                dp.DateChanged += (_, e) =>
                {
                    if (!_isApplyingProperties && e.NewDate is DateTimeOffset dto)
                    {
                        _events.SendDoubleChanged(handle, dto.ToUnixTimeSeconds());
                    }
                };
                return dp;
            }

            case "colorPicker":
            {
                var cp = new ColorPicker();
                cp.ColorChanged += (_, e) =>
                {
                    if (!_isApplyingProperties)
                    {
                        var c = e.NewColor;
                        var hex = $"#{c.A:X2}{c.R:X2}{c.G:X2}{c.B:X2}";
                        _events.SendTextChanged(handle, hex);
                    }
                };
                return cp;
            }

            case "progress":
                return node.HasDoubleValue
                    ? new ProgressBar()
                    : new ProgressRing { IsActive = true };

            case "gauge":
                return new ProgressBar();

            case "canvas":
                return new Canvas();

            case "divider":
                return new Border { Height = 1, HorizontalAlignment = HorizontalAlignment.Stretch };

            case "spacer":
                return new Grid();

            case "color":
            case "shape":
            case "linearGradient":
            case "radialGradient":
            case "groupBox":
                return new Border();

            case "disclosureGroup":
            {
                var exp = new Expander();
                exp.Expanding += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, true);
                };
                exp.Collapsed += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, false);
                };
                return exp;
            }

            case "vStack":
            case "grid":
            case "lazyVGrid":
            case "vSplitView":
            case "form":
            case "section":
            case "list":
            case "table":
            case "contentUnavailable":
            case "toolbar":
            case "sheet":
            case "popover":
            case "alert":
            case "confirmationDialog":
            case "contextMenu":
            case "swipeActions":
                return new StackPanel { Orientation = Orientation.Vertical };

            case "hStack":
            case "gridRow":
            case "lazyHGrid":
            case "hSplitView":
            case "inspector":
            case "tableRow":
                return new StackPanel { Orientation = Orientation.Horizontal };

            case "scrollView":
                return new ScrollViewer();

            case "navigationSplitView":
                return new NavigationView
                {
                    PaneDisplayMode = NavigationViewPaneDisplayMode.Auto,
                    IsBackButtonVisible = NavigationViewBackButtonVisible.Collapsed,
                    IsSettingsVisible = false,
                };

            case "navigationStack":
                return new StackPanel { Orientation = Orientation.Vertical };

            case "tabView":
                return new StackPanel { Orientation = Orientation.Vertical };

            default:
                return new Grid();
        }
    }

    private void ApplyProperties(StrataWinUIWidgetNode node, UIElement element)
    {
        _isApplyingProperties = true;
        try
        {
            element.Opacity = node.Opacity;

            if (element is FrameworkElement fe)
            {
                if (node.Padding is { } pad)
                {
                    fe.Margin = new Thickness(pad.Left, pad.Top, pad.Right, pad.Bottom);
                }
                if (node.Width is double w) fe.Width = w;
                if (node.Height is double h) fe.Height = h;
                if (node.MinWidth is double minW) fe.MinWidth = minW;
                if (node.MaxWidth is double maxW) fe.MaxWidth = maxW;
                if (node.MinHeight is double minH) fe.MinHeight = minH;
                if (node.MaxHeight is double maxH) fe.MaxHeight = maxH;
                if (node.FillMaxWidth)
                {
                    fe.HorizontalAlignment = HorizontalAlignment.Stretch;
                }
                else if (node.HorizontalAlignment is string hAlign)
                {
                    fe.HorizontalAlignment = hAlign switch
                    {
                        "leading" => HorizontalAlignment.Left,
                        "trailing" => HorizontalAlignment.Right,
                        "center" => HorizontalAlignment.Center,
                        _ => fe.HorizontalAlignment,
                    };
                }
                if (node.FillMaxHeight)
                {
                    fe.VerticalAlignment = VerticalAlignment.Stretch;
                }
                else if (node.VerticalAlignment is string vAlign)
                {
                    fe.VerticalAlignment = vAlign switch
                    {
                        "top" => VerticalAlignment.Top,
                        "bottom" => VerticalAlignment.Bottom,
                        "center" => VerticalAlignment.Center,
                        _ => fe.VerticalAlignment,
                    };
                }
                if (!string.IsNullOrEmpty(node.TooltipText))
                {
                    ToolTipService.SetToolTip(fe, node.TooltipText);
                }
                if (!string.IsNullOrEmpty(node.AutomationName))
                {
                    AutomationProperties.SetName(fe, node.AutomationName);
                }
                if (!string.IsNullOrEmpty(node.AccessibilityHint))
                {
                    AutomationProperties.SetHelpText(fe, node.AccessibilityHint);
                }
                if (!string.IsNullOrEmpty(node.AccessibilityIdentifier))
                {
                    AutomationProperties.SetAutomationId(fe, node.AccessibilityIdentifier);
                }
            }

            if (element is Control control)
            {
                control.IsEnabled = !node.IsDisabled;
                if (node.IsFocused)
                {
                    control.Focus(FocusState.Programmatic);
                }
            }

            switch (element)
            {
                case TextBlock tb:
                    tb.Text = node.Text ?? string.Empty;
                    if (node.FontSize is double fs) tb.FontSize = fs;
                    if (node.FluentFontFamily is string fam) tb.FontFamily = new FontFamily(fam);
                    if (node.FluentFontWeight is string fw) tb.FontWeight = ParseFontWeight(fw);
                    tb.FontStyle = node.IsItalic ? FontStyle.Italic : FontStyle.Normal;
                    if (node.LineLimit is int lines) tb.MaxLines = lines;
                    if (node.TextAlignment is string ta)
                    {
                        tb.TextAlignment = ta switch
                        {
                            "center" => TextAlignment.Center,
                            "trailing" => TextAlignment.Right,
                            _ => TextAlignment.Left,
                        };
                    }
                    if (TryParseColor(node.ForegroundHex, out var fg)) tb.Foreground = new SolidColorBrush(fg);
                    break;

                case DropDownButton menuBtn:
                    menuBtn.Content = node.Title ?? "Menu";
                    if (node.Options is { Count: > 0 } menuItems)
                    {
                        var flyout = new MenuFlyout();
                        for (var i = 0; i < menuItems.Count; i++)
                        {
                            var idx = i;
                            var item = new MenuFlyoutItem { Text = menuItems[i] };
                            item.Click += (_, _) => _events.SendSelectionChanged(node.Handle, idx);
                            flyout.Items.Add(item);
                        }
                        menuBtn.Flyout = flyout;
                    }
                    break;

                case Button btn:
                    if (node.Title is not null && node.SafeChildren.Count == 0)
                    {
                        btn.Content = node.Title;
                    }
                    if (!string.IsNullOrEmpty(node.FluentButtonStyle) &&
                        Application.Current?.Resources.TryGetValue(node.FluentButtonStyle, out var styleObj) == true &&
                        styleObj is Style style)
                    {
                        btn.Style = style;
                    }
                    ApplyKeyboardAccelerator(btn, node.AcceleratorKey, node.AcceleratorModifiers);
                    break;

                case ToggleSwitch toggle:
                    toggle.Header = node.Title ?? string.Empty;
                    toggle.IsOn = node.IsOn;
                    break;

                case TextBox textBox:
                    if (textBox.Text != (node.Text ?? string.Empty))
                    {
                        textBox.Text = node.Text ?? string.Empty;
                    }
                    textBox.PlaceholderText = node.Placeholder ?? string.Empty;
                    break;

                case PasswordBox pwdBox:
                    if (pwdBox.Password != (node.Text ?? string.Empty))
                    {
                        pwdBox.Password = node.Text ?? string.Empty;
                    }
                    pwdBox.PlaceholderText = node.Placeholder ?? string.Empty;
                    break;

                case Slider slider:
                    slider.Minimum = node.RangeLower;
                    slider.Maximum = node.RangeUpper;
                    slider.StepFrequency = node.StepValue > 0 ? node.StepValue : 0.01;
                    slider.Value = node.DoubleValue;
                    break;

                case NumberBox numBox:
                    numBox.Header = node.Title ?? string.Empty;
                    numBox.Minimum = node.RangeLower;
                    numBox.Maximum = node.RangeUpper;
                    numBox.SmallChange = node.StepValue > 0 ? node.StepValue : 1.0;
                    numBox.Value = node.DoubleValue;
                    break;

                case HyperlinkButton link:
                    link.Content = node.Title ?? node.UrlString ?? string.Empty;
                    if (Uri.TryCreate(node.UrlString, UriKind.Absolute, out var uri))
                    {
                        link.NavigateUri = uri;
                    }
                    break;

                case FontIcon icon:
                    icon.Glyph = node.FluentGlyph ?? "\uE946";
                    break;

                case Microsoft.UI.Xaml.Controls.Image img:
                    if (!string.IsNullOrEmpty(node.ImageDataBase64) &&
                        !string.Equals(img.Tag as string, node.ImageDataBase64, StringComparison.Ordinal))
                    {
                        try
                        {
                            var bytes = Convert.FromBase64String(node.ImageDataBase64);
                            var bitmap = new BitmapImage();
                            using var ms = new MemoryStream(bytes);
                            bitmap.SetSource(ms.AsRandomAccessStream());
                            img.Source = bitmap;
                            img.Tag = node.ImageDataBase64;
                        }
                        catch
                        {
                            // Ignore malformed image payloads gracefully.
                        }
                    }
                    break;

                case ScrollViewer scroller:
                    switch (node.ScrollAxes)
                    {
                        case "horizontal":
                            scroller.HorizontalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.HorizontalScrollMode = ScrollMode.Auto;
                            scroller.VerticalScrollBarVisibility = ScrollBarVisibility.Disabled;
                            scroller.VerticalScrollMode = ScrollMode.Disabled;
                            break;
                        case "both":
                            scroller.HorizontalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.HorizontalScrollMode = ScrollMode.Auto;
                            scroller.VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.VerticalScrollMode = ScrollMode.Auto;
                            break;
                        default:
                            scroller.HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled;
                            scroller.HorizontalScrollMode = ScrollMode.Disabled;
                            scroller.VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.VerticalScrollMode = ScrollMode.Auto;
                            break;
                    }
                    break;

                case Expander expander:
                    expander.Header = node.Title ?? string.Empty;
                    expander.IsExpanded = node.IsExpanded;
                    break;

                case ComboBox combo:
                    combo.Header = node.Title ?? string.Empty;
                    if (node.Options is not null)
                    {
                        combo.ItemsSource = node.Options;
                    }
                    if (node.SelectedIndex >= 0 && node.Options is not null && node.SelectedIndex < node.Options.Count)
                    {
                        combo.SelectedIndex = node.SelectedIndex;
                    }
                    break;

                case AutoSuggestBox search:
                    if (search.Text != (node.Text ?? string.Empty))
                    {
                        search.Text = node.Text ?? string.Empty;
                    }
                    search.PlaceholderText = node.Placeholder ?? "Search";
                    break;

                case ProgressBar bar:
                    bar.Minimum = node.RangeLower;
                    bar.Maximum = node.RangeUpper > node.RangeLower ? node.RangeUpper : node.RangeLower + 1.0;
                    bar.Value = node.DoubleValue;
                    break;

                case CalendarDatePicker dp:
                    dp.Header = node.Title ?? string.Empty;
                    if (node.DoubleValue > 0)
                    {
                        dp.Date = DateTimeOffset.FromUnixTimeSeconds((long)node.DoubleValue);
                    }
                    break;

                case Canvas canvas:
                    RenderWinUICanvas(canvas, node.CanvasCommandsJson);
                    break;

                case Border border:
                    if (node.ShapeKind is "circle" or "capsule")
                    {
                        border.CornerRadius = new CornerRadius(9999);
                    }
                    else if (node.CornerRadius is double cr)
                    {
                        border.CornerRadius = new CornerRadius(cr);
                    }
                    else if (node.ShapeKind == "roundedRectangle")
                    {
                        border.CornerRadius = new CornerRadius(8);
                    }
                    if (node.GradientStops is { Count: >= 2 } stops)
                    {
                        if (node.Kind == "radialGradient")
                        {
                            var radial = new RadialGradientBrush
                            {
                                Center = new Point(0.5, 0.5),
                                GradientOrigin = new Point(0.5, 0.5),
                                RadiusX = 0.5,
                                RadiusY = 0.5,
                            };
                            foreach (var stop in stops)
                            {
                                if (TryParseColor(stop.ColorHex, out var sc))
                                {
                                    radial.GradientStops.Add(new GradientStop { Color = sc, Offset = stop.Location });
                                }
                            }
                            border.Background = radial;
                        }
                        else
                        {
                            var brush = new LinearGradientBrush
                            {
                                StartPoint = new Point(0, 0),
                                EndPoint = new Point(1, 1),
                            };
                            foreach (var stop in stops)
                            {
                                if (TryParseColor(stop.ColorHex, out var sc))
                                {
                                    brush.GradientStops.Add(new GradientStop { Color = sc, Offset = stop.Location });
                                }
                            }
                            border.Background = brush;
                        }
                    }
                    else if (TryParseColor(node.FillHex ?? node.BackgroundHex, out var bg))
                    {
                        border.Background = new SolidColorBrush(bg);
                    }
                    var effectiveBorderHex = node.StrokeHex ?? node.BorderHex;
                    var effectiveBorderWidth = node.StrokeWidth ?? node.BorderWidth;
                    if (TryParseColor(effectiveBorderHex, out var bc) && effectiveBorderWidth is double bw)
                    {
                        border.BorderBrush = new SolidColorBrush(bc);
                        border.BorderThickness = new Thickness(bw);
                    }
                    break;

                case StackPanel stack:
                    stack.Spacing = node.Spacing;
                    break;
            }
        }
        finally
        {
            _isApplyingProperties = false;
        }
    }

    private static void ApplyKeyboardAccelerator(
        UIElement element,
        string? key,
        IReadOnlyList<string>? modifiers)
    {
        element.KeyboardAccelerators.Clear();
        if (string.IsNullOrEmpty(key)) return;

        var upper = char.ToUpperInvariant(key[0]);
        if (!Enum.TryParse<VirtualKey>(upper.ToString(), out var vk))
        {
            return;
        }

        var mods = VirtualKeyModifiers.None;
        if (modifiers is not null)
        {
            foreach (var m in modifiers)
            {
                if (m == "Control") mods |= VirtualKeyModifiers.Control;
                if (m == "Shift") mods |= VirtualKeyModifiers.Shift;
                if (m == "Menu") mods |= VirtualKeyModifiers.Menu;
            }
        }

        element.KeyboardAccelerators.Add(new KeyboardAccelerator { Key = vk, Modifiers = mods });
    }

    private static FontWeight ParseFontWeight(string weight) => weight switch
    {
        "Thin" => FontWeights.Thin,
        "Light" => FontWeights.Light,
        "Medium" => FontWeights.Medium,
        "SemiBold" => FontWeights.SemiBold,
        "Bold" => FontWeights.Bold,
        "ExtraBold" => FontWeights.ExtraBold,
        "Black" => FontWeights.Black,
        _ => FontWeights.Normal,
    };

    private static bool TryParseColor(string? hex, out Color color)
    {
        color = default;
        if (string.IsNullOrEmpty(hex) || hex.Length != 9 || hex[0] != '#')
        {
            return false;
        }
        try
        {
            var a = Convert.ToByte(hex.Substring(1, 2), 16);
            var r = Convert.ToByte(hex.Substring(3, 2), 16);
            var g = Convert.ToByte(hex.Substring(5, 2), 16);
            var b = Convert.ToByte(hex.Substring(7, 2), 16);
            color = Color.FromArgb(a, r, g, b);
            return true;
        }
        catch
        {
            return false;
        }
    }

    private static void RenderWinUICanvas(Canvas canvas, string? commandsJson)
    {
        canvas.Children.Clear();
        if (string.IsNullOrWhiteSpace(commandsJson))
        {
            return;
        }

        using var doc = JsonDocument.Parse(commandsJson);
        if (doc.RootElement.ValueKind != JsonValueKind.Array)
        {
            return;
        }

        foreach (var cmd in doc.RootElement.EnumerateArray())
        {
            if (cmd.TryGetProperty("drawText", out var drawTextEl))
            {
                var tb = new TextBlock
                {
                    Text = drawTextEl.TryGetProperty("text", out var t) ? t.GetString() ?? string.Empty : string.Empty,
                    FontSize = drawTextEl.TryGetProperty("fontSize", out var fs) ? fs.GetDouble() : 14.0,
                };
                if (drawTextEl.TryGetProperty("at", out var pt))
                {
                    Canvas.SetLeft(tb, pt.TryGetProperty("x", out var x) ? x.GetDouble() : 0);
                    Canvas.SetTop(tb, pt.TryGetProperty("y", out var y) ? y.GetDouble() : 0);
                }
                canvas.Children.Add(tb);
            }
            else if (cmd.TryGetProperty("fill", out var fillEl))
            {
                AddCanvasPathElements(canvas, fillEl, isStroke: false);
            }
            else if (cmd.TryGetProperty("stroke", out var strokeEl))
            {
                AddCanvasPathElements(canvas, strokeEl, isStroke: true);
            }
        }
    }

    private static void AddCanvasPathElements(Canvas canvas, JsonElement payload, bool isStroke)
    {
        var color = ParseColorObject(payload, "color");
        var brush = new SolidColorBrush(color);
        var lineWidth = payload.TryGetProperty("lineWidth", out var lw) ? lw.GetDouble() : 1.0;

        if (!payload.TryGetProperty("path", out var pathArr) || pathArr.ValueKind != JsonValueKind.Array)
        {
            return;
        }

        var polyPoints = new PointCollection();
        foreach (var el in pathArr.EnumerateArray())
        {
            if (el.TryGetProperty("move", out var mv) && mv.TryGetProperty("to", out var mvPt))
            {
                polyPoints.Add(new Point(mvPt.GetProperty("x").GetDouble(), mvPt.GetProperty("y").GetDouble()));
            }
            else if (el.TryGetProperty("line", out var ln) && ln.TryGetProperty("to", out var lnPt))
            {
                polyPoints.Add(new Point(lnPt.GetProperty("x").GetDouble(), lnPt.GetProperty("y").GetDouble()));
            }
            else if (el.TryGetProperty("rect", out var rectWrap) && rectWrap.TryGetProperty("_0", out var r))
            {
                var rectShape = new Rectangle
                {
                    Width = r.GetProperty("size").GetProperty("width").GetDouble(),
                    Height = r.GetProperty("size").GetProperty("height").GetDouble(),
                    Fill = isStroke ? null : brush,
                    Stroke = isStroke ? brush : null,
                    StrokeThickness = isStroke ? lineWidth : 0,
                };
                Canvas.SetLeft(rectShape, r.GetProperty("origin").GetProperty("x").GetDouble());
                Canvas.SetTop(rectShape, r.GetProperty("origin").GetProperty("y").GetDouble());
                canvas.Children.Add(rectShape);
            }
            else if (el.TryGetProperty("ellipse", out var ellWrap) && ellWrap.TryGetProperty("_0", out var er))
            {
                var ellipse = new Ellipse
                {
                    Width = er.GetProperty("size").GetProperty("width").GetDouble(),
                    Height = er.GetProperty("size").GetProperty("height").GetDouble(),
                    Fill = isStroke ? null : brush,
                    Stroke = isStroke ? brush : null,
                    StrokeThickness = isStroke ? lineWidth : 0,
                };
                Canvas.SetLeft(ellipse, er.GetProperty("origin").GetProperty("x").GetDouble());
                Canvas.SetTop(ellipse, er.GetProperty("origin").GetProperty("y").GetDouble());
                canvas.Children.Add(ellipse);
            }
        }

        if (polyPoints.Count >= 2)
        {
            var polyline = new Polyline
            {
                Points = polyPoints,
                Stroke = brush,
                StrokeThickness = lineWidth,
            };
            canvas.Children.Add(polyline);
        }
    }

    private static Color ParseColorObject(JsonElement parent, string propName)
    {
        if (!parent.TryGetProperty(propName, out var c) || c.ValueKind != JsonValueKind.Object)
        {
            return Color.FromArgb(255, 0, 0, 0);
        }
        byte ToByte(string k, double fallback) =>
            (byte)Math.Clamp(Math.Round((c.TryGetProperty(k, out var v) ? v.GetDouble() : fallback) * 255.0), 0, 255);
        return Color.FromArgb(ToByte("opacity", 1.0), ToByte("red", 0.0), ToByte("green", 0.0), ToByte("blue", 0.0));
    }
}
