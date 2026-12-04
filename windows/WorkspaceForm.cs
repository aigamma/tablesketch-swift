using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Linq;
using System.Windows.Forms;

internal static class Studio
{
    internal static readonly Color Ink = Color.FromArgb(38, 32, 46);
    internal static readonly Color Muted = Color.FromArgb(96, 88, 104);
    internal static readonly Color Rail = Color.FromArgb(38, 32, 49);
    internal static readonly Color RailText = Color.FromArgb(222, 214, 233);
    internal static readonly Color Paper = Color.FromArgb(252, 250, 246);
    internal static readonly Color Board = Color.FromArgb(244, 241, 235);
    internal static readonly Color Line = Color.FromArgb(214, 209, 207);
    internal static readonly Color Violet = Color.FromArgb(100, 65, 160);
    internal static readonly Color Lavender = Color.FromArgb(231, 220, 248);
    internal static readonly float Zoom = GetZoom();

    private static float GetZoom()
    {
        using (Graphics g = Graphics.FromHwnd(IntPtr.Zero)) return g.DpiX / 96f;
    }

    internal static int Px(float n) { return (int)Math.Round(n * Zoom); }
    internal static void Place(Control c, float x, float y, float w, float h)
    {
        c.SetBounds(Px(x), Px(y), Math.Max(0, Px(w)), Math.Max(0, Px(h)));
    }

    internal static void Round(Graphics g, RectangleF r, float radius, Color fill, Color stroke, float weight)
    {
        using (GraphicsPath p = new GraphicsPath()) {
            float d = radius * 2;
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            using (Brush b = new SolidBrush(fill)) g.FillPath(b, p);
            if (weight > 0) using (Pen pen = new Pen(stroke, weight)) g.DrawPath(pen, p);
        }
    }

    internal static void Text(Graphics g, string text, RectangleF rect, float size, Color color,
        string family = "Segoe UI", FontStyle style = FontStyle.Regular, bool right = false)
    {
        if (rect.Width < 1 || rect.Height < 1) return;
        using (Font font = new Font(family, size, style, GraphicsUnit.Pixel))
        using (Brush brush = new SolidBrush(color))
        using (StringFormat fmt = new StringFormat(StringFormatFlags.NoWrap)) {
            fmt.Trimming = StringTrimming.EllipsisCharacter;
            fmt.Alignment = right ? StringAlignment.Far : StringAlignment.Near;
            fmt.LineAlignment = StringAlignment.Center;
            g.DrawString(text, font, brush, rect, fmt);
        }
    }

    internal static Button Button(string text, Color fill, Color foreground, EventHandler click)
    {
        Button b = new Button {
            Text = text, FlatStyle = FlatStyle.Flat, BackColor = fill, ForeColor = foreground,
            Font = new Font("Segoe UI", 9f, FontStyle.Bold), UseVisualStyleBackColor = false,
            Cursor = Cursors.Hand
        };
        b.FlatAppearance.BorderSize = 0;
        b.Click += click;
        return b;
    }

    internal static void TableIcon(Graphics g, float x, float y, float size, Color color)
    {
        using (Pen p = new Pen(color, 1.3f)) {
            g.DrawRectangle(p, x, y + 1, size, size * 0.78f);
            g.DrawLine(p, x, y + size * 0.36f, x + size, y + size * 0.36f);
            g.DrawLine(p, x + size * 0.36f, y + size * 0.36f, x + size * 0.36f, y + size * 0.78f + 1);
        }
    }
}

public sealed class WorkspaceForm : Form
{
    private readonly SketchWorkspace workspace;
    private string selectedId = "albums";
    private bool diagramMode = true;
    private bool refreshing;
    private readonly Panel header = new Panel();
    private readonly Panel rail = new Panel();
    private readonly ListBox tables = new ListBox();
    private readonly ListBox relationships = new ListBox();
    private readonly SchemaView board;
    private readonly Panel inspector = new Panel();
    private readonly DataGridView grid = new DataGridView();
    private readonly Button diagramTab, recordsTab, importButton, linkButton;
    private SketchTable Selected { get { return workspace.Document.tables.Find(t => t.id == selectedId); } }

    public WorkspaceForm(SketchWorkspace workspace)
    {
        this.workspace = workspace;
        Text = "TableSketch";
        AutoScaleMode = AutoScaleMode.None;
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Studio.Paper;
        Font = new Font("Segoe UI", 9f);
        KeyPreview = true;
        DoubleBuffered = true;
        MinimumSize = SizeFromClientSize(new Size(Studio.Px(690), Studio.Px(440)));
        Rectangle workArea = Screen.FromControl(this).WorkingArea;
        Size proposed = SizeFromClientSize(new Size(Studio.Px(1240), Studio.Px(780)));
        Size = new Size(Math.Min(proposed.Width, workArea.Width), Math.Min(proposed.Height, workArea.Height));

        board = new SchemaView(id => SelectTable(id));
        importButton = Studio.Button("+  Import table", Studio.Violet, Color.White, ShowImport);
        linkButton = Studio.Button("Link fields", Studio.Lavender, Studio.Violet, ShowLinks);
        diagramTab = Studio.Button("Diagram", Studio.Paper, Studio.Violet, delegate { SetMode(true); });
        recordsTab = Studio.Button("Records", Studio.Paper, Studio.Muted, delegate { SetMode(false); });
        header.BackColor = Studio.Paper;
        header.Paint += PaintHeader;
        header.Controls.AddRange(new Control[] { diagramTab, recordsTab, linkButton, importButton });
        rail.BackColor = Studio.Rail;
        rail.Paint += PaintRail;
        SetupList(tables, "Tables", 39);
        SetupList(relationships, "Field relationships", 41);
        tables.DrawItem += DrawTable;
        relationships.DrawItem += DrawLink;
        tables.SelectedIndexChanged += delegate {
            if (!refreshing && tables.SelectedIndex >= 0)
                SelectTable(workspace.Document.tables[tables.SelectedIndex].id);
        };
        rail.Controls.AddRange(new Control[] { tables, relationships });
        inspector.BackColor = Studio.Paper;
        inspector.Paint += PaintInspector;
        SetupGrid();
        inspector.Controls.Add(grid);
        Controls.AddRange(new Control[] { rail, header, board, inspector });
        RefreshDocument(selectedId);
    }

    private static void SetupList(ListBox list, string accessibleName, int itemHeight)
    {
        list.AccessibleName = accessibleName;
        list.DrawMode = DrawMode.OwnerDrawFixed;
        list.ItemHeight = Studio.Px(itemHeight);
        list.BorderStyle = BorderStyle.None;
        list.BackColor = Studio.Rail;
        list.ForeColor = Studio.RailText;
        list.IntegralHeight = false;
        list.HorizontalScrollbar = false;
    }

    private void SetupGrid()
    {
        grid.AccessibleName = "Table records";
        grid.ReadOnly = true;
        grid.AllowUserToAddRows = false;
        grid.AllowUserToDeleteRows = false;
        grid.AllowUserToResizeRows = false;
        grid.RowHeadersVisible = false;
        grid.MultiSelect = false;
        grid.SelectionMode = DataGridViewSelectionMode.FullRowSelect;
        grid.BorderStyle = BorderStyle.None;
        grid.CellBorderStyle = DataGridViewCellBorderStyle.SingleHorizontal;
        grid.GridColor = Color.FromArgb(232, 227, 222);
        grid.BackgroundColor = Studio.Paper;
        grid.EnableHeadersVisualStyles = false;
        grid.ColumnHeadersBorderStyle = DataGridViewHeaderBorderStyle.None;
        grid.ColumnHeadersHeightSizeMode = DataGridViewColumnHeadersHeightSizeMode.DisableResizing;
        grid.ColumnHeadersHeight = Studio.Px(30);
        grid.ColumnHeadersDefaultCellStyle.BackColor = Studio.Board;
        grid.ColumnHeadersDefaultCellStyle.ForeColor = Studio.Muted;
        grid.ColumnHeadersDefaultCellStyle.Font = new Font("Consolas", 9f, FontStyle.Bold);
        grid.ColumnHeadersDefaultCellStyle.Padding = new Padding(Studio.Px(7), 0, 0, 0);
        grid.DefaultCellStyle.ForeColor = Studio.Ink;
        grid.DefaultCellStyle.BackColor = Studio.Paper;
        grid.DefaultCellStyle.SelectionBackColor = Studio.Lavender;
        grid.DefaultCellStyle.SelectionForeColor = Studio.Ink;
        grid.DefaultCellStyle.Padding = new Padding(Studio.Px(7), 0, 0, 0);
        grid.RowTemplate.Height = Studio.Px(29);
        grid.AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill;
        grid.ClipboardCopyMode = DataGridViewClipboardCopyMode.EnableAlwaysIncludeHeaderText;
    }

    private void RefreshDocument(string preferred)
    {
        refreshing = true;
        tables.Items.Clear();
        relationships.Items.Clear();
        foreach (SketchTable table in workspace.Document.tables) tables.Items.Add(table.name);
        foreach (SketchLink link in workspace.Document.links)
            relationships.Items.Add(FieldName(link.fromTable, link.fromField) + " to " + FieldName(link.toTable, link.toField));
        refreshing = false;
        SketchTable first = workspace.Document.tables.Find(t => t.id == preferred) ?? workspace.Document.tables.FirstOrDefault();
        SelectTable(first == null ? null : first.id);
        PerformLayout();
        rail.Invalidate(true);
        header.Invalidate();
    }

    private string FieldName(string id, string field)
    {
        SketchTable table = workspace.Document.tables.Find(t => t.id == id);
        return (table == null ? id : table.name) + "." + field;
    }

    private void SelectTable(string id)
    {
        selectedId = id;
        refreshing = true;
        tables.SelectedIndex = workspace.Document.tables.FindIndex(t => t.id == id);
        refreshing = false;
        board.SetModel(workspace.Document, selectedId);
        if (board.Visible) board.RevealSelection();
        grid.SuspendLayout();
        try {
            grid.Rows.Clear();
            grid.Columns.Clear();
            SketchTable table = Selected;
            if (table != null && table.fields.Count > 0) {
                foreach (SketchField field in table.fields) {
                    DataGridViewTextBoxColumn column = new DataGridViewTextBoxColumn {
                        HeaderText = field.name, MinimumWidth = Studio.Px(80),
                        FillWeight = field.type == "TEXT" ? 210f : (field.name == "id" ? 66f : 100f),
                        SortMode = DataGridViewColumnSortMode.NotSortable
                    };
                    grid.Columns.Add(column);
                }
                foreach (List<string> row in table.rows) grid.Rows.Add(row.Cast<object>().ToArray());
            }
            grid.CurrentCell = null;
        } finally { grid.ResumeLayout(); }
        tables.Invalidate();
        inspector.Invalidate();
    }

    private void SetMode(bool diagram)
    {
        diagramMode = diagram;
        diagramTab.ForeColor = diagram ? Studio.Violet : Studio.Muted;
        recordsTab.ForeColor = diagram ? Studio.Muted : Studio.Violet;
        board.Visible = diagram;
        PerformLayout();
        if (diagram) board.RevealSelection();
        header.Invalidate();
    }

    private void ShowImport(object sender, EventArgs e)
    {
        using (ImportTableDialog dialog = new ImportTableDialog(workspace)) {
            if (dialog.ShowDialog(this) != DialogResult.OK) return;
            RefreshDocument(dialog.ImportedId);
            SetMode(false);
        }
    }

    private void ShowLinks(object sender, EventArgs e)
    {
        using (LinkFieldsDialog dialog = new LinkFieldsDialog(workspace)) {
            if (dialog.ShowDialog(this) != DialogResult.OK) return;
            RefreshDocument(dialog.LinkedTableId);
            SetMode(true);
        }
    }

    protected override bool ProcessCmdKey(ref Message msg, Keys keyData)
    {
        if (keyData == (Keys.Control | Keys.Shift | Keys.I)) { ShowImport(this, EventArgs.Empty); return true; }
        return base.ProcessCmdKey(ref msg, keyData);
    }

    protected override void OnLayout(LayoutEventArgs e)
    {
        base.OnLayout(e);
        if (board == null || importButton == null || grid.Parent == null) return;
        float w = ClientSize.Width / Studio.Zoom, h = ClientSize.Height / Studio.Zoom;
        float left = w >= 1050 ? 206 : (w >= 850 ? 177 : 148);
        float width = w - left;
        float top = h < 580 ? 111 : 133;
        float canvas = diagramMode ? Math.Max(180, (h - top) * 0.58f) : 0;
        Studio.Place(rail, 0, 0, left, h);
        Studio.Place(header, left, 0, width, top);
        Studio.Place(linkButton, width - 232, 24, 91, 35);
        Studio.Place(importButton, width - 131, 24, 113, 35);
        Studio.Place(diagramTab, 23, top - 39, 76, 35);
        Studio.Place(recordsTab, 110, top - 39, 76, 35);
        float linkHeight = Math.Min(Math.Min(5, workspace.Document.links.Count) * 41, Math.Max(60, h * 0.28f));
        float linkTop = h - linkHeight - 19;
        Studio.Place(tables, 10, 108, left - 20, Math.Max(48, linkTop - 150));
        Studio.Place(relationships, 15, linkTop, left - 26, linkHeight);
        Studio.Place(board, left, top, width, canvas);
        Studio.Place(inspector, left, top + canvas, width, h - top - canvas);
        Studio.Place(grid, 22, 48, width - 44, h - top - canvas - 54);
        rail.Invalidate();
        header.Invalidate();
    }

    private static void Prepare(Graphics g)
    {
        g.ScaleTransform(Studio.Zoom, Studio.Zoom);
        g.SmoothingMode = SmoothingMode.AntiAlias;
    }

    private void PaintHeader(object sender, PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        Prepare(g);
        float w = header.Width / Studio.Zoom, h = header.Height / Studio.Zoom;
        bool narrow = w < 670;
        float x = narrow ? 19 : 100;
        if (!narrow) DrawSleeve(g);
        Studio.Text(g, "Record shop", new RectangleF(x, 8, w - x - 245, 57), narrow ? 31 : 40, Studio.Ink, "Georgia", FontStyle.Bold);
        string stats = String.Format("{0} tables   /   {1} relationships   /   {2} records",
            workspace.Document.tables.Count, workspace.Document.links.Count, workspace.Document.tables.Sum(t => t.rows.Count));
        Studio.Text(g, stats, new RectangleF(x, 60, w - x - 7, 21), 13, Studio.Muted);
        using (Pen pen = new Pen(Studio.Line)) g.DrawLine(pen, 0, h - 1, w, h - 1);
        using (Brush b = new SolidBrush(Studio.Violet)) g.FillRectangle(b, diagramMode ? 23 : 110, h - 3, 76, 3);
    }

    private static void DrawSleeve(Graphics g)
    {
        RectangleF cover = new RectangleF(24, 18, 62, 62);
        GraphicsState state = g.Save();
        g.SetClip(cover);
        using (Brush b = new SolidBrush(Color.FromArgb(199, 175, 229))) g.FillRectangle(b, cover);
        using (Brush b = new SolidBrush(Studio.Rail)) g.FillEllipse(b, 35, 25, 59, 59);
        using (Pen p = new Pen(Color.FromArgb(108, 97, 117), .8f))
            foreach (int i in new int[] { 3, 6, 11, 15 }) g.DrawEllipse(p, 35 + i, 25 + i, 59 - 2 * i, 59 - 2 * i);
        using (Brush b = new SolidBrush(Color.FromArgb(235, 180, 111))) g.FillEllipse(b, 54, 44, 21, 21);
        using (Brush b = new SolidBrush(Studio.Rail)) g.FillEllipse(b, 62.5f, 52.5f, 4, 4);
        using (Brush b = new SolidBrush(Studio.Violet)) g.FillPolygon(b, new PointF[] { new PointF(24, 40), new PointF(58, 80), new PointF(24, 80) });
        g.Restore(state);
    }

    private void PaintRail(object sender, PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        Prepare(g);
        float width = rail.Width / Studio.Zoom;
        Studio.Round(g, new RectangleF(16, 23, 31, 31), 6, Color.FromArgb(205, 184, 234), Color.Empty, 0);
        using (Pen pen = new Pen(Studio.Rail, 1.7f)) {
            g.DrawPolygon(pen, new PointF[] { new PointF(22, 35), new PointF(31.5f, 30), new PointF(41, 35), new PointF(31.5f, 40) });
            g.DrawLines(pen, new PointF[] { new PointF(22, 40), new PointF(31.5f, 45), new PointF(41, 40) });
        }
        Studio.Text(g, "TableSketch", new RectangleF(52, 19, width - 55, 37), width < 160 ? 14 : 20, Color.White, "Segoe UI", FontStyle.Bold);
        Studio.Text(g, "TABLES", new RectangleF(17, 77, width - 55, 22), 11, Studio.RailText, "Segoe UI", FontStyle.Bold);
        Studio.Text(g, tables.Items.Count.ToString(), new RectangleF(width - 50, 77, 31, 22), 11, Studio.RailText, "Consolas", FontStyle.Bold, true);
        float y = relationships.Top / Studio.Zoom - 36;
        using (Pen p = new Pen(Color.FromArgb(76, 66, 88))) g.DrawLine(p, 17, y - 9, width - 17, y - 9);
        Studio.Text(g, "RELATIONSHIPS", new RectangleF(17, y + 3, width - 45, 25), 10, Studio.RailText, "Segoe UI", FontStyle.Bold);
        Studio.Text(g, relationships.Items.Count.ToString(), new RectangleF(width - 41, y + 3, 21, 25), 11, Studio.RailText, "Consolas", FontStyle.Bold, true);
    }

    private void DrawTable(object sender, DrawItemEventArgs e)
    {
        if (e.Index < 0 || e.Index >= workspace.Document.tables.Count) return;
        SketchTable t = workspace.Document.tables[e.Index];
        Graphics g = e.Graphics;
        GraphicsState state = g.Save();
        g.TranslateTransform(e.Bounds.X, e.Bounds.Y);
        Prepare(g);
        float w = e.Bounds.Width / Studio.Zoom, h = e.Bounds.Height / Studio.Zoom;
        using (Brush b = new SolidBrush(Studio.Rail)) g.FillRectangle(b, 0, 0, w, h);
        bool selected = t.id == selectedId;
        if (selected) Studio.Round(g, new RectangleF(1, 1, w - 2, h - 3), 6, Color.FromArgb(84, 65, 111), Color.Empty, 0);
        Color text = selected ? Color.White : Studio.RailText;
        Studio.TableIcon(g, 10, 13, 13, text);
        Studio.Text(g, t.name, new RectangleF(31, 0, w - 66, h - 1), 13, text, "Consolas", selected ? FontStyle.Bold : FontStyle.Regular);
        Studio.Text(g, t.rows.Count.ToString(), new RectangleF(w - 36, 0, 26, h - 1), 11, text, "Consolas", FontStyle.Regular, true);
        g.Restore(state);
        if (tables.Focused && (e.State & DrawItemState.Focus) != 0) e.DrawFocusRectangle();
    }

    private void DrawLink(object sender, DrawItemEventArgs e)
    {
        if (e.Index < 0 || e.Index >= workspace.Document.links.Count) return;
        SketchLink link = workspace.Document.links[e.Index];
        Graphics g = e.Graphics;
        GraphicsState state = g.Save();
        g.TranslateTransform(e.Bounds.X, e.Bounds.Y);
        Prepare(g);
        float w = e.Bounds.Width / Studio.Zoom;
        Studio.Text(g, FieldName(link.fromTable, link.fromField), new RectangleF(2, 1, w - 3, 19), 12, Color.White, "Consolas", FontStyle.Bold);
        Studio.Text(g, "\u2192 " + FieldName(link.toTable, link.toField), new RectangleF(3, 18, w - 5, 19), 11, Studio.RailText, "Consolas");
        g.Restore(state);
    }

    private void PaintInspector(object sender, PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        Prepare(g);
        using (Pen p = new Pen(Studio.Line)) g.DrawLine(p, 0, 0, inspector.Width / Studio.Zoom, 0);
        SketchTable table = Selected;
        if (table == null) return;
        Studio.TableIcon(g, 24, 17, 16, Studio.Violet);
        float width = inspector.Width / Studio.Zoom;
        Studio.Text(g, table.name, new RectangleF(47, 5, width - 200, 37), 20, Studio.Ink, "Consolas", FontStyle.Bold);
        string count = table.rows.Count + (table.rows.Count == 1 ? " record" : " records");
        Studio.Text(g, count, new RectangleF(width - 145, 8, 121, 32), 12, Studio.Muted, "Segoe UI", FontStyle.Regular, true);
    }
}
