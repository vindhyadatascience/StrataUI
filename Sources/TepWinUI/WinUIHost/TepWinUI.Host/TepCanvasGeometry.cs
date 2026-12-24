using System.Text.Json;
using Microsoft.UI.Xaml.Media;
using Windows.Foundation;

namespace TepWinUI.Host;

/// <summary>Turns the elements of a Path on the wire into one geometry, so a path is filled and stroked as a whole.</summary>
internal static class TepCanvasGeometry
{
    /// <summary>The geometry of a wire path, or null when it draws nothing.</summary>
    public static PathGeometry? From(JsonElement elements)
    {
        // Overlapping subpaths fill together, as in SwiftUI; WinUI's default leaves holes.
        var geometry = new PathGeometry { FillRule = FillRule.Nonzero };
        PathFigure? figure = null;
        var current = new Point();

        PathFigure Begin(Point at, bool closed = false)
        {
            figure = new PathFigure { StartPoint = at, IsClosed = closed };
            geometry.Figures.Add(figure);
            current = at;
            return figure;
        }

        foreach (var element in elements.EnumerateArray())
        {
            if (element.TryGetProperty("move", out var move))
            {
                Begin(PointIn(move, "to"));
            }
            else if (element.TryGetProperty("line", out var line))
            {
                var to = PointIn(line, "to");
                (figure ?? Begin(current)).Segments.Add(new LineSegment { Point = to });
                current = to;
            }
            else if (element.TryGetProperty("quadCurve", out var quad))
            {
                var to = PointIn(quad, "to");
                (figure ?? Begin(current)).Segments.Add(new QuadraticBezierSegment { Point1 = PointIn(quad, "control"), Point2 = to });
                current = to;
            }
            else if (element.TryGetProperty("curve", out var curve))
            {
                var to = PointIn(curve, "to");
                (figure ?? Begin(current)).Segments.Add(new BezierSegment
                {
                    Point1 = PointIn(curve, "control1"),
                    Point2 = PointIn(curve, "control2"),
                    Point3 = to,
                });
                current = to;
            }
            else if (element.TryGetProperty("arc", out var arc))
            {
                var center = PointIn(arc, "center");
                var radius = Math.Max(arc.GetProperty("radius").GetDouble(), 0);
                var start = arc.GetProperty("startAngleRadians").GetDouble();
                var sweep = arc.GetProperty("endAngleRadians").GetDouble() - start;
                var clockwise = arc.GetProperty("clockwise").GetBoolean();
                if (clockwise && sweep <= 0) sweep += 2 * Math.PI;
                if (!clockwise && sweep >= 0) sweep -= 2 * Math.PI;
                sweep = Math.Clamp(sweep, -2 * Math.PI, 2 * Math.PI);
                Point At(double angle) => new(center.X + Math.Cos(angle) * radius, center.Y + Math.Sin(angle) * radius);

                // An arc continues the figure it is in with a line to where it starts.
                if (figure is null) Begin(At(start));
                else figure.Segments.Add(new LineSegment { Point = At(start) });
                // In halves: an arc segment cannot end where it starts, as a full circle does.
                AddArc(figure!, At(start + sweep / 2), radius, radius, sweep > 0);
                AddArc(figure!, At(start + sweep), radius, radius, sweep > 0);
                current = At(start + sweep);
            }
            else if (element.TryGetProperty("closeSubpath", out _))
            {
                if (figure is null) continue;
                figure.IsClosed = true;
                current = figure.StartPoint;
                figure = null; // what follows starts a figure of its own, from here
            }
            else if (element.TryGetProperty("rect", out var rect))
            {
                AddRoundedRect(Begin, RectIn(rect), 0);
                figure = null;
            }
            else if (element.TryGetProperty("roundedRect", out var rounded))
            {
                AddRoundedRect(Begin, RectIn(rounded), rounded.TryGetProperty("cornerRadius", out var r) ? r.GetDouble() : 0);
                figure = null;
            }
            else if (element.TryGetProperty("ellipse", out var ellipse))
            {
                var box = RectIn(ellipse);
                var middle = box.Y + box.Height / 2;
                var oval = Begin(new Point(box.Left, middle), closed: true);
                AddArc(oval, new Point(box.Right, middle), box.Width / 2, box.Height / 2, clockwise: true);
                AddArc(oval, new Point(box.Left, middle), box.Width / 2, box.Height / 2, clockwise: true);
                figure = null;
            }
        }
        return geometry.Figures.Count == 0 ? null : geometry;
    }

    private static void AddRoundedRect(Func<Point, bool, PathFigure> begin, Rect box, double cornerRadius)
    {
        var r = Math.Clamp(cornerRadius, 0, Math.Min(box.Width, box.Height) / 2);
        var figure = begin(new Point(box.Left + r, box.Top), true);
        void Side(double x, double y) => figure.Segments.Add(new LineSegment { Point = new Point(x, y) });
        void Corner(double x, double y)
        {
            if (r > 0) AddArc(figure, new Point(x, y), r, r, clockwise: true);
        }
        Side(box.Right - r, box.Top);
        Corner(box.Right, box.Top + r);
        Side(box.Right, box.Bottom - r);
        Corner(box.Right - r, box.Bottom);
        Side(box.Left + r, box.Bottom);
        Corner(box.Left, box.Bottom - r);
        Side(box.Left, box.Top + r);
        Corner(box.Left + r, box.Top);
    }

    private static void AddArc(PathFigure figure, Point to, double radiusX, double radiusY, bool clockwise) =>
        figure.Segments.Add(new ArcSegment
        {
            Point = to,
            Size = new Size(radiusX, radiusY),
            SweepDirection = clockwise ? SweepDirection.Clockwise : SweepDirection.Counterclockwise,
        });

    public static Point PointIn(JsonElement element, string name)
    {
        var point = element.GetProperty(name);
        return new Point(point.GetProperty("x").GetDouble(), point.GetProperty("y").GetDouble());
    }

    public static Rect RectIn(JsonElement element, string name = "_0")
    {
        var rect = element.GetProperty(name);
        var origin = rect.GetProperty("origin");
        var size = rect.GetProperty("size");
        return new Rect(origin.GetProperty("x").GetDouble(), origin.GetProperty("y").GetDouble(),
            Math.Max(size.GetProperty("width").GetDouble(), 0), Math.Max(size.GetProperty("height").GetDouble(), 0));
    }
}
