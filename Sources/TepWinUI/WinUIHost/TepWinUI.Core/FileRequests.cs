using System.Text.Json.Serialization;

namespace TepWinUI.Core;

/// <summary>What Swift's <c>.fileImporter</c>, <c>.fileExporter</c> and documents ask the person for.</summary>
public sealed record TepWinUIFileRequest(
    [property: JsonPropertyName("id")] ulong Id,
    [property: JsonPropertyName("kind")] string Kind, // "open", "folder" or "save"
    [property: JsonPropertyName("mimeTypes")] IReadOnlyList<string>? MimeTypes = null,
    [property: JsonPropertyName("suffixes")] IReadOnlyList<string>? Suffixes = null,
    [property: JsonPropertyName("allowsMultiple")] bool AllowsMultiple = false,
    [property: JsonPropertyName("picksPhotos")] bool PicksPhotos = false,
    [property: JsonPropertyName("name")] string? Name = null,
    [property: JsonPropertyName("confirmationLabel")] string? ConfirmationLabel = null,
    [property: JsonPropertyName("message")] string? Message = null
)
{
    /// <summary>
    /// The extensions to offer, without dots: those asked for, then those that Windows has registered
    /// for the MIME types. None if every file will do.
    /// </summary>
    /// <param name="registered">Extensions with their dot, and the MIME type registered for each.</param>
    public IReadOnlyList<string> Extensions(IEnumerable<(string Extension, string MimeType)> registered)
    {
        var extensions = new List<string>(Suffixes ?? []);
        var types = MimeTypes ?? [];
        if (types.Count > 0)
        {
            extensions.AddRange(registered
                .Where(entry => types.Any(type => Matches(entry.MimeType, type)))
                .Select(entry => entry.Extension.TrimStart('.')));
        }
        return extensions.Distinct(StringComparer.OrdinalIgnoreCase).ToList();
    }

    private static bool Matches(string mimeType, string wanted) => wanted.EndsWith("/*", StringComparison.Ordinal)
        ? mimeType.StartsWith(wanted[..^1], StringComparison.OrdinalIgnoreCase)
        : mimeType.Equals(wanted, StringComparison.OrdinalIgnoreCase);

    /// <summary>The suggested name, without the characters that Windows refuses in one.</summary>
    public string? SafeName => string.IsNullOrWhiteSpace(Name)
        ? null
        : string.Concat(Name.Select(c => c < ' ' || "<>:\"/\\|?*".Contains(c) ? '-' : c)).TrimEnd('.', ' ');
}

/// <summary>What the person chose. No paths and no error means that they closed the dialog.</summary>
public sealed record TepWinUIFileAnswer(
    [property: JsonPropertyName("id")] ulong Id,
    [property: JsonPropertyName("paths")] IReadOnlyList<string> Paths,
    [property: JsonPropertyName("error")] string? Error = null
);
