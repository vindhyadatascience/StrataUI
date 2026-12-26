using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;

namespace TepWinUI.Host;

internal static class TepPanelChildren
{
    /// <summary>
    /// A panel's children as they are now, for one pass of its layout: measuring one can add or remove others.
    /// Going through <see cref="Panel.Children"/> itself makes several wrappers each time, and .NET counts each as
    /// memory held outside of it: enough of them set off a full garbage collection in the middle of an update.
    /// </summary>
    public static UIElement[] ChildrenNow(this Panel panel)
    {
        var children = panel.Children;
        var now = new UIElement[children.Count];
        for (var i = 0; i < now.Length; i++) now[i] = children[i];
        return now;
    }
}
