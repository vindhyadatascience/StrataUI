using System.Diagnostics;

namespace TepWinUI.Core;

/// <summary>
/// Opt-in timing for slow UI-thread work: set TEPUI_TRACE_FILE to a path and every Swift call
/// or batch apply that takes longer than TEPUI_TRACE_MS (default 30) is appended to it.
/// </summary>
public static class TimingTrace
{
    private static readonly string? Path = Environment.GetEnvironmentVariable("TEPUI_TRACE_FILE");
    private static readonly double ThresholdMs =
        double.TryParse(Environment.GetEnvironmentVariable("TEPUI_TRACE_MS"), out var ms) ? ms : 30;

    /// <summary>Batches at least this long are dumped (TEPUI_TRACE_DUMP_BYTES, default 2 MB).</summary>
    public static readonly int DumpBytes =
        int.TryParse(Environment.GetEnvironmentVariable("TEPUI_TRACE_DUMP_BYTES"), out var bytes) ? bytes : 2_000_000;

    /// <summary>Writes the first oversized batch beside the trace file, to see what made it large.</summary>
    public static void DumpLarge(string json)
    {
        if (Path is null || _dumped || json.Length < DumpBytes) return;
        _dumped = true;
        try { File.WriteAllText(Path + ".large.json", json); } catch (IOException) { }
    }
    private static bool _dumped;

    public static long Start() => Path is null ? 0 : Stopwatch.GetTimestamp();

    /// <summary>
    /// With TEPUI_TRACE_MS=0, also logs each Swift call as it starts, so a call that never
    /// returns (a hang) shows up as a begin line with no matching end line.
    /// </summary>
    public static void Mark(string label)
    {
        if (Path is null || ThresholdMs > 0) return;
        try { File.AppendAllText(Path, $"{DateTime.Now:HH:mm:ss.fff} {label}{Environment.NewLine}"); }
        catch (IOException) { }
    }

    public static long Begin(string label)
    {
        if (Path is null) return 0;
        if (ThresholdMs <= 0)
        {
            if (label.Length > 160) label = label[..160];
            try { File.AppendAllText(Path, $"{DateTime.Now:HH:mm:ss.fff} begin {label}{Environment.NewLine}"); }
            catch (IOException) { }
        }
        return Stopwatch.GetTimestamp();
    }

    /// <summary>Logs <paramref name="label"/> when the Swift call (started → returned) plus the apply (returned → now) is slow.</summary>
    public static void Report(string label, long started, long returned, int batchLength)
    {
        if (Path is null) return;
        var now = Stopwatch.GetTimestamp();
        var swiftMs = Stopwatch.GetElapsedTime(started, returned).TotalMilliseconds;
        var applyMs = Stopwatch.GetElapsedTime(returned, now).TotalMilliseconds;
        if (swiftMs + applyMs < ThresholdMs) return;
        if (label.Length > 160) label = label[..160];
        try
        {
            File.AppendAllText(Path,
                $"{DateTime.Now:HH:mm:ss.fff} swift={swiftMs:F0}ms apply={applyMs:F0}ms batch={batchLength} {label}{Environment.NewLine}");
        }
        catch (IOException)
        {
            // Diagnostics never take the app down.
        }
    }
}
