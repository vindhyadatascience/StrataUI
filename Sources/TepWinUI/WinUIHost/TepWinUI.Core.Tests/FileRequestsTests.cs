using System.Text.Json;
using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class FileRequestsTests
{
    private static readonly (string, string)[] Registered =
        [(".jpg", "image/jpeg"), (".JPEG", "image/jpeg"), (".png", "image/png"), (".txt", "text/plain"), (".zip", "application/x-zip-compressed")];

    [Theory]
    [InlineData("image/jpeg", "jpg", "jpg JPEG")]
    [InlineData("image/*", null, "jpg JPEG png")]
    [InlineData("application/zip", "zip", "zip")]
    [InlineData(null, "note", "note")]
    [InlineData(null, null, "")]
    public void TheDialogOffersEveryExtensionOfAType(string? mimeType, string? suffix, string expected)
    {
        var request = new TepWinUIFileRequest(1, "open", mimeType is null ? [] : [mimeType], suffix is null ? null : [suffix]);
        Assert.Equal(expected, string.Join(" ", request.Extensions(Registered)));
    }

    [Theory]
    [InlineData("Plan: a/b?", "Plan- a-b-")]
    [InlineData("Notes. ", "Notes")]
    [InlineData("  ", null)]
    public void TheSuggestedNameIsOneWindowsAccepts(string name, string? expected) =>
        Assert.Equal(expected, new TepWinUIFileRequest(1, "save", Name: name).SafeName);

    [Fact]
    public void ARequestAndItsAnswerCrossTheBridge()
    {
        const string command = """{"action":"chooseFiles","id":"","sessionID":7,"files":{"id":3,"kind":"open","mimeTypes":["text/plain"],"suffixes":["txt"],"allowsMultiple":true,"picksPhotos":false,"message":"Pick one"}}""";
        var files = JsonSerializer.Deserialize<TepWinUIHostCommand>(command)!.Files!;
        Assert.Equal((3ul, "open", true, "Pick one"), (files.Id, files.Kind, files.AllowsMultiple, files.Message));
        Assert.Equal("""{"id":3,"paths":["C:\\a.txt"],"error":null}""", JsonSerializer.Serialize(new TepWinUIFileAnswer(3, ["C:\\a.txt"])));
    }
}
