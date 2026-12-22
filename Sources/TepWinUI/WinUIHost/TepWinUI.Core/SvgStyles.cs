using System.Text.RegularExpressions;
using System.Xml;
using System.Xml.Linq;

namespace TepWinUI.Core;

/// <summary>
/// Direct2D's SVG renderer skips &lt;style&gt; sheets, so artwork that colors its shapes by class
/// (Illustrator's export) comes out black. This writes simple rules (<c>.a</c>, <c>rect</c>,
/// <c>rect.a</c>, <c>#id</c>, <c>*</c>, and lists of them) onto the shapes as attributes.
/// </summary>
public static partial class SvgStyles
{
    /// <summary>The same picture without a style sheet, or null when there is nothing to change.</summary>
    public static string? Inline(string svg)
    {
        if (!svg.Contains("<style", StringComparison.Ordinal)) return null;
        XDocument document;
        try
        {
            // Illustrator declares entities in a DOCTYPE; no external file is ever fetched.
            var settings = new XmlReaderSettings { DtdProcessing = DtdProcessing.Parse, XmlResolver = null, MaxCharactersFromEntities = 1_000_000 };
            using var reader = XmlReader.Create(new StringReader(svg), settings);
            document = XDocument.Load(reader, LoadOptions.PreserveWhitespace);
        }
        catch (XmlException)
        {
            return null;
        }

        var sheets = document.Descendants().Where(e => e.Name.LocalName == "style").ToList();
        var rules = new List<(string Tag, string Kind, string Name, int Weight, string Property, string Value)>();
        foreach (var sheet in sheets)
        {
            foreach (Match rule in Rule().Matches(Comment().Replace(sheet.Value, "")))
            {
                foreach (var selector in rule.Groups["selectors"].Value.Split(','))
                {
                    if (Selector().Match(selector.Trim()) is not { Success: true } s) continue;
                    var (tag, kind, name) = (s.Groups["tag"].Value, s.Groups["kind"].Value, s.Groups["name"].Value);
                    if (tag.Length == 0 && kind.Length == 0) continue;
                    var weight = (kind == "#" ? 100 : kind == "." ? 10 : 0) + (tag is "" or "*" ? 0 : 1);
                    foreach (var (property, value) in Declarations(rule.Groups["body"].Value)) rules.Add((tag, kind, name, weight, property, value));
                }
            }
        }
        if (rules.Count == 0) return null;
        rules = rules.OrderBy(r => r.Weight).ToList(); // stable: of equal weights the later rule wins

        foreach (var element in document.Descendants().Where(e => e.Name.LocalName != "style"))
        {
            var classes = ((string?)element.Attribute("class") ?? "").Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries);
            var id = (string?)element.Attribute("id");
            var style = new Dictionary<string, string>();
            foreach (var rule in rules)
            {
                if (rule.Tag is not ("" or "*") && rule.Tag != element.Name.LocalName) continue;
                if (rule.Kind == "." ? !classes.Contains(rule.Name) : rule.Kind == "#" && rule.Name != id) continue;
                style[rule.Property] = rule.Value;
            }
            // A sheet outranks an attribute; the element's own style outranks both.
            foreach (var (property, value) in Declarations((string?)element.Attribute("style") ?? "")) style[property] = value;
            foreach (var (property, value) in style) element.SetAttributeValue(property, value);
        }
        foreach (var sheet in sheets) sheet.Remove();
        document.DocumentType?.Remove();
        return document.ToString(SaveOptions.DisableFormatting);
    }

    private static IEnumerable<(string Property, string Value)> Declarations(string body)
    {
        foreach (var declaration in body.Split(';'))
        {
            var colon = declaration.IndexOf(':');
            if (colon <= 0) continue;
            var property = declaration[..colon].Trim();
            var value = declaration[(colon + 1)..].Replace("!important", "").Trim();
            if (value.Length > 0 && Property().IsMatch(property)) yield return (property, value);
        }
    }

    [GeneratedRegex(@"(?<selectors>[^{}]+)\{(?<body>[^{}]*)\}")]
    private static partial Regex Rule();

    [GeneratedRegex(@"^(?<tag>[A-Za-z]+|\*)?(?:(?<kind>[.#])(?<name>[\w-]+))?$")]
    private static partial Regex Selector();

    [GeneratedRegex(@"^[a-z][a-z-]*$")]
    private static partial Regex Property();

    [GeneratedRegex(@"/\*.*?\*/", RegexOptions.Singleline)]
    private static partial Regex Comment();
}
