namespace TepWinUI.Core;

/// <summary>
/// Wakes every window when Swift has work for the UI thread. Swift keeps one callback for the whole
/// process, so a second window must not replace the first one's, nor clear it on closing.
/// </summary>
/// <param name="register">
/// Gives Swift the callback, or takes it back with null. Add and Remove call it, on the UI thread;
/// Swift calls the callback on any thread.
/// </param>
public sealed class TepWakeups(Action<Action?> register)
{
    private volatile Action[] _wakeups = [];

    public void Add(Action wakeup)
    {
        _wakeups = [.. _wakeups, wakeup];
        if (_wakeups.Length == 1) register(WakeAll);
    }

    public void Remove(Action wakeup)
    {
        var index = Array.IndexOf(_wakeups, wakeup);
        if (index < 0) return;
        _wakeups = [.. _wakeups[..index], .. _wakeups[(index + 1)..]];
        // Swift waits until someone collects its work, which may have been left to this one.
        if (_wakeups.Length == 0) register(null);
        else WakeAll();
    }

    private void WakeAll()
    {
        foreach (var wakeup in _wakeups) wakeup();
    }
}
