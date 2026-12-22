using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>
/// A SelectorBar whose options that do not fit are in a "More" menu at its end, as
/// NavigationView's top pane does. SelectorBar alone scrolls, with nothing to show that it can.
/// </summary>
public sealed partial class TepSelectorBar : UserControl
{
    private readonly Row _row;

    /// <summary>The reader chose the option at this index.</summary>
    public event Action<int>? Chosen;

    public TepSelectorBar()
    {
        _row = new Row(this);
        Content = _row;
        IsTabStop = false;
    }

    public SelectorBar Bar => _row.Bar;
    public DropDownButton More => _row.More;
    public IReadOnlyList<string> Options { get; private set; } = Array.Empty<string>();
    public int SelectedIndex { get; private set; } = -1;

    public void Apply(IReadOnlyList<string> options, int selected, string name)
    {
        AutomationProperties.SetName(Bar, name);
        var changed = !Options.SequenceEqual(options);
        if (!changed && SelectedIndex == selected) return;
        if (changed) Options = options.ToList();
        SelectedIndex = selected;
        _row.Refresh(changed);
    }

    private void Choose(int index)
    {
        if (index != SelectedIndex) Chosen?.Invoke(index);
    }

    private sealed partial class Row : Panel
    {
        private const double FallbackItemPadding = 24;
        /// <summary>
        /// The room SelectorBar keeps on each side of a label. It is left out of the row's size, so
        /// the first label, not the room before it, lines up with the views above and below.
        /// </summary>
        private const double Edge = FallbackItemPadding / 2;
        private readonly TepSelectorBar _owner;
        private readonly TextBlock _ruler = new();
        private readonly MenuFlyout _menu = new();
        private double[] _widths = Array.Empty<double>();
        private List<int> _shown = new();
        private bool _updating;
        private bool _measuredIdeal;

        public readonly SelectorBar Bar = new();
        public readonly DropDownButton More = new() { Content = "More", VerticalAlignment = VerticalAlignment.Center };

        public Row(TepSelectorBar owner)
        {
            _owner = owner;
            More.Background = new Microsoft.UI.Xaml.Media.SolidColorBrush(Microsoft.UI.Colors.Transparent);
            More.BorderThickness = new Thickness(0);
            More.Flyout = _menu;
            Children.Add(Bar);
            Children.Add(More);
            Bar.SelectionChanged += (_, _) =>
            {
                if (_updating || Bar.SelectedItem is null) return;
                var place = Bar.Items.IndexOf(Bar.SelectedItem);
                if (place >= 0 && place < _shown.Count) _owner.Choose(_shown[place]);
            };
        }

        public void Refresh(bool optionsChanged)
        {
            if (optionsChanged)
            {
                _widths = _owner.Options.Select(ItemWidth).ToArray();
                _shown = new List<int>();
            }
            Select();
            InvalidateMeasure();
        }

        private double ItemWidth(string text)
        {
            _ruler.Text = text;
            _ruler.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            return Math.Ceiling(_ruler.DesiredSize.Width) + FallbackItemPadding;
        }

        private void Select()
        {
            var place = _shown.IndexOf(_owner.SelectedIndex);
            var wanted = place >= 0 && place < Bar.Items.Count ? Bar.Items[place] : null;
            if (ReferenceEquals(Bar.SelectedItem, wanted)) return;
            _updating = true;
            try { Bar.SelectedItem = wanted; } finally { _updating = false; }
        }

        private void Show(IReadOnlyList<int> shown)
        {
            if (_shown.SequenceEqual(shown) && Bar.Items.Count == shown.Count) return;
            _shown = shown.ToList();
            _updating = true;
            try
            {
                Bar.SelectedItem = null;
                Bar.Items.Clear();
                foreach (var index in _shown) Bar.Items.Add(new SelectorBarItem { Text = _owner.Options[index] });
            }
            finally { _updating = false; }
            Select();

            _menu.Items.Clear();
            for (var index = 0; index < _owner.Options.Count; index++)
            {
                if (_shown.Contains(index)) continue;
                var chosen = index;
                var item = new MenuFlyoutItem { Text = _owner.Options[index] };
                item.Click += (_, _) => _owner.Choose(chosen);
                _menu.Items.Add(item);
            }
        }

        private void ShowAfterLayout(IReadOnlyList<int> fitting)
        {
            // The options may have changed since; the next layout decides again.
            if (fitting.Any(index => index >= _owner.Options.Count)) return;
            Show(fitting);
            InvalidateMeasure();
        }

        protected override Size MeasureOverride(Size available)
        {
            More.Measure(new Size(double.PositiveInfinity, available.Height));
            var moreWidth = More.DesiredSize.Width;
            // Asked for its ideal width, the row answers with every option's and changes nothing:
            // the finite offer that follows, or the arranged width, decides what is shown.
            var ideal = double.IsInfinity(available.Width);
            _measuredIdeal = ideal;
            if (!ideal || _shown.Count == 0)
            {
                Show(SelectorOverflow.Shown(_widths, available.Width + 2 * Edge, moreWidth, _owner.SelectedIndex));
            }
            var overflowing = _shown.Count < _widths.Length;
            Bar.Measure(new Size(ideal ? double.PositiveInfinity : Math.Max(0, available.Width + 2 * Edge - (overflowing ? moreWidth : 0)), available.Height));
            var height = Math.Max(Bar.DesiredSize.Height, overflowing ? More.DesiredSize.Height : 0);
            var width = ideal ? Math.Max(_widths.Sum(), Bar.DesiredSize.Width) : Bar.DesiredSize.Width + (overflowing ? moreWidth : 0);
            width = Math.Max(0, width - 2 * Edge);
            return new Size(ideal ? width : Math.Min(width, available.Width), height);
        }

        protected override Size ArrangeOverride(Size final)
        {
            if (_measuredIdeal)
            {
                // After this pass: new items inside it start layout again, in a cycle WinUI ends the app for.
                var fitting = SelectorOverflow.Shown(_widths, final.Width + 2 * Edge, More.DesiredSize.Width, _owner.SelectedIndex);
                if (!fitting.SequenceEqual(_shown)) DispatcherQueue.TryEnqueue(() => ShowAfterLayout(fitting));
            }
            var overflowing = _shown.Count < _widths.Length;
            var more = overflowing ? More.DesiredSize.Width : 0;
            var room = final.Width + 2 * Edge;
            var bar = overflowing ? Math.Min(Bar.DesiredSize.Width, Math.Max(0, room - more)) : room;
            Bar.Arrange(new Rect(-Edge, 0, bar, final.Height));
            // Out of the way rather than collapsed: a visibility change here would start layout again.
            More.Arrange(overflowing ? new Rect(bar - Edge, 0, more, final.Height) : new Rect(-10_000, 0, More.DesiredSize.Width, final.Height));
            More.IsTabStop = overflowing;
            AutomationProperties.SetAccessibilityView(More, overflowing ? Microsoft.UI.Xaml.Automation.Peers.AccessibilityView.Content
                                                                        : Microsoft.UI.Xaml.Automation.Peers.AccessibilityView.Raw);
            return final;
        }
    }
}
