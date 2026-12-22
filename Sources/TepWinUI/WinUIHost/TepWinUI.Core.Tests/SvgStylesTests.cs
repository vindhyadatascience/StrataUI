using System.Xml.Linq;
using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class SvgStylesTests
{
    private static XElement Shape(string svg, string id) => XDocument.Parse(svg).Descendants().Single(e => (string?)e.Attribute("id") == id);

    [Fact]
    public void ClassRulesBecomeAttributes()
    {
        var svg = SvgStyles.Inline("""
            <?xml version="1.0" encoding="utf-8"?>
            <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2 1">
            <style type="text/css">
              /* .a{fill:#000000;} */
              .a{fill:#B43393;stroke:none;} .b,.c{fill:#1D2A5D;}
            </style>
            <rect id="one" class="a" width="1" height="1"/><rect id="two" class="x c" width="1" height="1"/><rect id="three" width="1" height="1"/>
            </svg>
            """);
        Assert.NotNull(svg);
        Assert.DoesNotContain("<style", svg);
        Assert.Equal("#B43393", (string?)Shape(svg!, "one").Attribute("fill"));
        Assert.Equal("none", (string?)Shape(svg!, "one").Attribute("stroke"));
        Assert.Equal("#1D2A5D", (string?)Shape(svg!, "two").Attribute("fill"));
        Assert.Null(Shape(svg!, "three").Attribute("fill"));
    }

    [Fact]
    public void TheMoreSpecificRuleWinsAndAnElementsOwnStyleWinsOverAll()
    {
        var svg = SvgStyles.Inline("""
            <svg xmlns="http://www.w3.org/2000/svg"><style>#one{fill:red} rect.a{fill:green} .a{fill:blue} rect{fill:gray} * {opacity:.5}</style>
            <rect id="one" class="a"/><rect id="two" class="a" fill="black"/><path id="three" class="a" style="fill:white"/></svg>
            """);
        Assert.Equal("red", (string?)Shape(svg!, "one").Attribute("fill"));
        Assert.Equal("green", (string?)Shape(svg!, "two").Attribute("fill"));
        Assert.Equal("white", (string?)Shape(svg!, "three").Attribute("fill"));
        Assert.Equal(".5", (string?)Shape(svg!, "three").Attribute("opacity"));
    }

    [Theory]
    [InlineData("<svg xmlns=\"http://www.w3.org/2000/svg\"><rect fill=\"red\"/></svg>")] // no sheet
    [InlineData("<svg xmlns=\"http://www.w3.org/2000/svg\"><style>g > .a{fill:red}</style><rect class=\"a\"/></svg>")] // no rule it understands
    [InlineData("<svg><style>.a{fill:red}</style><rect class=\"a\"></svg>")] // not XML
    public void OtherPicturesAreLeftAlone(string svg) => Assert.Null(SvgStyles.Inline(svg));
}
