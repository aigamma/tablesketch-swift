using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Linq;
using System.Windows.Forms;

internal sealed class SchemaView : ScrollableControl
{
    private const float Header = 42, Row = 30;
    private sealed class Card
    {
        internal SketchTable Table;
        internal RectangleF Rect;
        internal int Column, RowIndex;
        internal float FieldY(int index) { return Rect.Top + Header + Row * (index + 0.5f); }
    }

    private readonly List<Card> cards = new List<Card>();
    private readonly Action<string> select;
    private SketchDocument document;
    private string selectedId;
    private SizeF space;
    private bool arranging;

    internal SchemaView(Action<string> select)
    {
        this.select = select;
        AccessibleName = "Relationship diagram";
        BackColor = Studio.Board;
        AutoScroll = true;
        SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint |
                 ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
    }

    internal void SetModel(SketchDocument doc, string selection)
    {
        document = doc;
        selectedId = selection;
        Arrange();
        Invalidate();
    }

    internal void RevealSelection()
    {
        Card active = cards.Find(c => c.Table.id == selectedId);
        if (active == null || ClientSize.Width == 0 || ClientSize.Height == 0) return;
        int x = -AutoScrollPosition.X, y = -AutoScrollPosition.Y;
        int left = Studio.Px(active.Rect.Left - 12), top = Studio.Px(active.Rect.Top - 12);
        int right = Studio.Px(active.Rect.Right + 12), bottom = Studio.Px(active.Rect.Bottom + 12);
        if (left < x || right > x + ClientSize.Width) x = left;
        if (top < y || bottom > y + ClientSize.Height) y = top;
        if (x != -AutoScrollPosition.X || y != -AutoScrollPosition.Y)
            AutoScrollPosition = new Point(Math.Max(0, x), Math.Max(0, y));
    }

    protected override void OnResize(EventArgs e)
    {
        base.OnResize(e);
        Arrange();
    }

    private void Arrange()
    {
        if (document == null || arranging || Width == 0) return;
        arranging = true;
        try {
            float width = Math.Max(728, ClientSize.Width / Studio.Zoom);
            float padding = 24;
            float cardWidth = Math.Min(258, (width - padding * 2 - 72) / 3);
            float gap = (width - padding * 2 - cardWidth * 3) / 2;
            float top = 25;
            cards.Clear();
            for (int start = 0; start < document.tables.Count; start += 3) {
                float bottom = top;
                for (int column = 0; column < Math.Min(3, document.tables.Count - start); column++) {
                    SketchTable table = document.tables[start + column];
                    RectangleF rect = new RectangleF(padding + column * (cardWidth + gap), top + 32 * column,
                                                     cardWidth, Header + Row * table.fields.Count + 4);
                    cards.Add(new Card { Table = table, Rect = rect, Column = column, RowIndex = start / 3 });
                    bottom = Math.Max(bottom, rect.Bottom);
                }
                top = bottom + 45;
            }
            float height = Math.Max(top, ClientSize.Height / Studio.Zoom);
            float centerOffset = (height - top) / 2;
            foreach (Card card in cards) card.Rect.Offset(0, centerOffset);
            space = new SizeF(width, height);
            Size extent = new Size(Studio.Px(width), Studio.Px(height));
            if (extent != AutoScrollMinSize) AutoScrollMinSize = extent;
        } finally { arranging = false; }
    }

    private Card Hit(Point point)
    {
        PointF p = new PointF((point.X - AutoScrollPosition.X) / Studio.Zoom,
                              (point.Y - AutoScrollPosition.Y) / Studio.Zoom);
        return cards.Find(c => c.Rect.Contains(p));
    }

    protected override void OnMouseMove(MouseEventArgs e)
    {
        base.OnMouseMove(e);
        Cursor = Hit(e.Location) == null ? Cursors.Default : Cursors.Hand;
    }

    protected override void OnMouseDown(MouseEventArgs e)
    {
        base.OnMouseDown(e);
        if (e.Button != MouseButtons.Left) return;
        Card hit = Hit(e.Location);
        if (hit != null) select(hit.Table.id);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        if (document == null) return;
        Graphics g = e.Graphics;
        g.TranslateTransform(AutoScrollPosition.X, AutoScrollPosition.Y);
        g.ScaleTransform(Studio.Zoom, Studio.Zoom);
        RectangleF visible = g.VisibleClipBounds;
        using (Brush b = new SolidBrush(Color.FromArgb(206, 199, 194))) {
            for (float y = (float)Math.Floor(visible.Top / 15) * 15 + 7; y < visible.Bottom; y += 15)
                for (float x = (float)Math.Floor(visible.Left / 15) * 15 + 7; x < visible.Right; x += 15)
                    g.FillRectangle(b, x, y, 1, 1);
        }
        g.SmoothingMode = SmoothingMode.AntiAlias;
        for (int i = 0; i < document.links.Count; i++) DrawLink(g, document.links[i], i);
        foreach (Card card in cards) if (visible.IntersectsWith(card.Rect)) DrawCard(g, card);
        float bottom = space.Height - 29;
        DrawTag(g, "PK", 24, bottom);
        Studio.Text(g, "Primary key", new RectangleF(50, bottom - 1, 75, 18), 12, Studio.Muted);
        DrawTag(g, "FK", 132, bottom);
        Studio.Text(g, "Foreign key", new RectangleF(158, bottom - 1, 82, 18), 12, Studio.Muted);
    }

    private static void DrawTag(Graphics g, string key, float x, float y)
    {
        bool pk = key == "PK";
        Color color = pk ? Color.FromArgb(104, 78, 37) : Studio.Violet;
        Studio.Round(g, new RectangleF(x, y, 22, 16), 3,
                     pk ? Color.FromArgb(244, 228, 180) : Studio.Lavender, Color.Empty, 0);
        Studio.Text(g, key, new RectangleF(x + 3, y, 19, 16), 10, color, "Consolas", FontStyle.Bold);
    }

    private void DrawCard(Graphics g, Card card)
    {
        RectangleF r = card.Rect;
        bool active = card.Table.id == selectedId;
        Color band = active ? Studio.Violet : Color.FromArgb(232, 227, 220);
        Color edge = active ? Studio.Violet : Color.FromArgb(172, 164, 169);
        Studio.Round(g, new RectangleF(r.X + 1, r.Y + 3, r.Width, r.Height), 8,
                     Color.FromArgb(20, 48, 39, 58), Color.Empty, 0);
        Studio.Round(g, r, 8, Studio.Paper, edge, active ? 2 : 1);
        Studio.Round(g, new RectangleF(r.X + 1, r.Y + 1, r.Width - 2, Header - 1), 7, band, Color.Empty, 0);
        using (Brush b = new SolidBrush(band)) g.FillRectangle(b, r.X + 1, r.Y + Header - 9, r.Width - 2, 9);
        Color headInk = active ? Color.White : Studio.Ink;
        Studio.TableIcon(g, r.X + 13, r.Y + 15, 16, headInk);
        Studio.Text(g, card.Table.name, new RectangleF(r.X + 36, r.Y, r.Width - 45, Header), 18, headInk, "Consolas", FontStyle.Bold);
        for (int i = 0; i < card.Table.fields.Count; i++) {
            SketchField field = card.Table.fields[i];
            float y = r.Y + Header + Row * i;
            float nameWidth = r.Width - 84 - (String.IsNullOrEmpty(field.key) ? 0 : 26);
            Studio.Text(g, field.name, new RectangleF(r.X + 11, y, nameWidth, Row), 13.5f, Studio.Ink, "Consolas");
            if (!String.IsNullOrEmpty(field.key)) {
                float tagAt = r.X + 16 + Math.Min(field.name.Length * 7.5f, nameWidth - 4);
                DrawTag(g, field.key, tagAt, y + 7);
            }
            Studio.Text(g, field.type.ToLowerInvariant(), new RectangleF(r.Right - 69, y, 59, Row), 11, Studio.Muted, "Consolas", FontStyle.Regular, true);
            if (i < card.Table.fields.Count - 1)
                using (Pen p = new Pen(Color.FromArgb(233, 228, 225))) g.DrawLine(p, r.X + 11, y + Row, r.Right - 11, y + Row);
        }
    }

    private void DrawLink(Graphics g, SketchLink link, int index)
    {
        Card source = cards.Find(c => c.Table.id == link.fromTable);
        Card target = cards.Find(c => c.Table.id == link.toTable);
        if (source == null || target == null) return;
        int fromIndex = source.Table.fields.FindIndex(f => f.name == link.fromField);
        int toIndex = target.Table.fields.FindIndex(f => f.name == link.toField);
        if (fromIndex < 0 || toIndex < 0) return;
        bool right = source.Column < target.Column;
        PointF a = new PointF(right ? source.Rect.Right : source.Rect.Left, source.FieldY(fromIndex));
        PointF b = new PointF(right ? target.Rect.Left : target.Rect.Right, target.FieldY(toIndex));
        List<PointF> pts = new List<PointF>();
        pts.Add(a);
        if (source.RowIndex == target.RowIndex && Math.Abs(source.Column - target.Column) == 1) {
            float mid = (a.X + b.X) / 2;
            pts.Add(new PointF(mid, a.Y));
            pts.Add(new PointF(mid, b.Y));
        } else {
            float lane = 11 + index % 3 * 3;
            float ex = a.X + (right ? lane : -lane), en = b.X + (right ? -lane : lane);
            IEnumerable<Card> row = cards.Where(c => c.RowIndex == source.RowIndex);
            float bridge = source.RowIndex < target.RowIndex ? row.Max(c => c.Rect.Bottom) + lane : row.Min(c => c.Rect.Top) - lane;
            pts.Add(new PointF(ex, a.Y)); pts.Add(new PointF(ex, bridge));
            pts.Add(new PointF(en, bridge)); pts.Add(new PointF(en, b.Y));
        }
        pts.Add(b);
        Color color = selectedId == source.Table.id || selectedId == target.Table.id ? Studio.Violet : Studio.Muted;
        using (Pen p = new Pen(color, 2)) {
            p.LineJoin = LineJoin.Round;
            g.DrawLines(p, pts.ToArray());
            float d = right ? -1 : 1;
            g.DrawLines(p, new PointF[] { new PointF(b.X + d * 7, b.Y - 4), b, new PointF(b.X + d * 7, b.Y + 4) });
        }
        using (Brush br = new SolidBrush(color)) g.FillEllipse(br, a.X - 3, a.Y - 3, 6, 6);
    }
}
