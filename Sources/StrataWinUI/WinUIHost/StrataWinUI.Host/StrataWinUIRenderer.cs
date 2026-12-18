using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using StrataWinUI.Core;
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
                return new FontIcon { FontFamily = new FontFamily("Segoe Fluent Icons") };

            case "progress":
                return new ProgressRing { IsActive = true };

            case "divider":
                return new Border { Height = 1, HorizontalAlignment = HorizontalAlignment.Stretch };

            case "spacer":
                return new Grid();

            case "color":
            case "shape":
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
            case "form":
            case "section":
            case "list":
            case "table":
            case "contentUnavailable":
            case "toolbar":
            case "sheet":
            case "alert":
                return new StackPanel { Orientation = Orientation.Vertical };

            case "hStack":
            case "gridRow":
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
                if (!string.IsNullOrEmpty(node.TooltipText))
                {
                    ToolTipService.SetToolTip(fe, node.TooltipText);
                }
                if (!string.IsNullOrEmpty(node.AutomationName))
                {
                    AutomationProperties.SetName(fe, node.AutomationName);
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
                    if (TryParseColor(node.ForegroundHex, out var fg)) tb.Foreground = new SolidColorBrush(fg);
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

                case Expander expander:
                    expander.Header = node.Title ?? string.Empty;
                    expander.IsExpanded = node.IsExpanded;
                    break;

                case Border border:
                    if (node.CornerRadius is double cr)
                    {
                        border.CornerRadius = new CornerRadius(cr);
                    }
                    if (TryParseColor(node.BackgroundHex, out var bg))
                    {
                        border.Background = new SolidColorBrush(bg);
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
}
