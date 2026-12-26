namespace TepWinUI.Core;

/// <summary>The rows of a list that a selection with Shift takes in.</summary>
public static class ListRowRange
{
    /// <summary>
    /// The numbers of the rows from one to another, in the order in which the list shows them. The
    /// numbers themselves say only which row was there first. Only the row clicked if the other is gone.
    /// </summary>
    /// <param name="numberOf">The number of a row; null for what isn't a row, whose children may be.</param>
    public static List<int> Between(
        ulong list, int anchor, int clicked, Func<ulong, IReadOnlyList<ulong>> childrenOf, Func<ulong, int?> numberOf)
    {
        List<int> shown = [];
        var next = new Stack<ulong>();
        void Push(ulong parent)
        {
            var children = childrenOf(parent);
            for (var i = children.Count - 1; i >= 0; i--) next.Push(children[i]);
        }
        Push(list);
        while (next.TryPop(out var view))
        {
            if (numberOf(view) is { } number) shown.Add(number);
            else Push(view);
        }
        var (from, to) = (shown.IndexOf(anchor), shown.IndexOf(clicked));
        if (from < 0 || to < 0) return [clicked];
        return shown.GetRange(Math.Min(from, to), Math.Abs(from - to) + 1);
    }
}
