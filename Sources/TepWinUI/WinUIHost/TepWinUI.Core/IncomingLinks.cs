namespace TepWinUI.Core;

/// <summary>
/// Links other programs open in this app, held until the Swift library can take them.
/// Links arrive on any thread; <see cref="Connect"/>'s deliver runs on the thread it is given.
/// </summary>
/// <param name="schemes">The schemes the app declares; a link with another one is not for it.</param>
public sealed class IncomingLinks(IEnumerable<string> schemes)
{
    private readonly string[] _schemes = [.. schemes];
    private readonly object _lock = new();
    private readonly List<string> _waiting = [];
    private Action<string>? _deliver;

    public void Receive(string? link)
    {
        if (link is null || !IsOurs(link)) return;
        Action<string>? deliver;
        lock (_lock)
        {
            deliver = _deliver;
            if (deliver is null) _waiting.Add(link);
        }
        deliver?.Invoke(link);
    }

    /// <summary>The link in the command line a registered program is started with ("app.exe" "scheme:…").</summary>
    public void ReceiveCommandLine(string? commandLine) =>
        Receive(commandLine?.Split([' ', '"', '\t'], StringSplitOptions.RemoveEmptyEntries).FirstOrDefault(IsOurs));

    public void Connect(Action<string> deliver)
    {
        string[] waiting;
        lock (_lock)
        {
            _deliver = deliver;
            waiting = [.. _waiting];
            _waiting.Clear();
        }
        foreach (var link in waiting) deliver(link);
    }

    private bool IsOurs(string link) =>
        _schemes.Any(scheme => link.StartsWith(scheme + ":", StringComparison.OrdinalIgnoreCase)) &&
        Uri.TryCreate(link, UriKind.Absolute, out _);
}
