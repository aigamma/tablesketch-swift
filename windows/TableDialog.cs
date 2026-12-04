using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

internal abstract class TableDialog : Form
{
    protected readonly Label Feedback;
    protected readonly Button Confirm;

    protected TableDialog(string title, string description, string action, int height)
    {
        Text = title;
        AutoScaleMode = AutoScaleMode.None;
        Font = new Font("Segoe UI", 9.5f);
        BackColor = Studio.Paper;
        ForeColor = Studio.Ink;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        StartPosition = FormStartPosition.CenterParent;
        MinimizeBox = MaximizeBox = false;
        ShowInTaskbar = false;
        ClientSize = new Size(Studio.Px(462), Studio.Px(height));
        Label heading = AddLabel(title, 20, 13, 421, 40);
        heading.Font = new Font("Georgia", 19, FontStyle.Bold);
        Label intro = AddLabel(description, 21, 59, 418, 43);
        intro.ForeColor = Studio.Muted;
        Feedback = AddLabel("", 21, height - 97, 420, 50);
        Feedback.ForeColor = Color.FromArgb(150, 43, 46);
        Feedback.AccessibleName = "Validation message";
        Button cancel = Studio.Button("Cancel", Studio.Board, Studio.Ink, delegate { DialogResult = DialogResult.Cancel; });
        Confirm = Studio.Button(action, Studio.Violet, Color.White, delegate { Submit(); });
        Studio.Place(cancel, 250, height - 48, 82, 32);
        Studio.Place(Confirm, 342, height - 48, 99, 32);
        Controls.Add(cancel);
        Controls.Add(Confirm);
        CancelButton = cancel;
        AcceptButton = Confirm;
    }

    protected Label AddLabel(string text, float x, float y, float width, float height)
    {
        Label label = new Label { Text = text, AutoSize = false, TextAlign = ContentAlignment.MiddleLeft };
        Studio.Place(label, x, y, width, height);
        Controls.Add(label);
        return label;
    }

    protected void ShowError(Exception ex)
    {
        Feedback.Text = ex.Message;
        Feedback.AccessibleDescription = Feedback.Text;
    }

    protected abstract void Submit();
}

internal sealed class ImportTableDialog : TableDialog
{
    private readonly SketchWorkspace workspace;
    private readonly TextBox nameInput = new TextBox();
    private readonly TextBox paste = new TextBox();
    internal string ImportedId { get; private set; }

    internal ImportTableDialog(SketchWorkspace workspace)
        : base("Import table", "Paste comma- or tab-separated data. The first row supplies the field names.", "Import", 433)
    {
        this.workspace = workspace;
        AddLabel("&Table name", 21, 103, 410, 21).TabIndex = 0;
        nameInput.AccessibleName = "Table name";
        nameInput.TabIndex = 1;
        Studio.Place(nameInput, 21, 128, 419, 27);
        Controls.Add(nameInput);
        AddLabel("Table &data", 21, 165, 410, 21).TabIndex = 2;
        paste.AccessibleName = "Comma- or tab-separated data";
        paste.Multiline = true;
        paste.WordWrap = false;
        paste.AcceptsReturn = true;
        paste.AcceptsTab = false;
        paste.ScrollBars = ScrollBars.Both;
        paste.Font = new Font("Consolas", 9f);
        paste.TabIndex = 3;
        paste.MaxLength = 0;
        Studio.Place(paste, 21, 189, 419, 143);
        Controls.Add(paste);
        Confirm.TabIndex = 4;
        Confirm.Enabled = false;
        EventHandler changed = delegate {
            Confirm.Enabled = !String.IsNullOrWhiteSpace(nameInput.Text) && !String.IsNullOrWhiteSpace(paste.Text);
            Feedback.Text = "";
        };
        nameInput.TextChanged += changed;
        paste.TextChanged += changed;
        Shown += delegate { nameInput.Focus(); };
    }

    protected override void Submit()
    {
        try {
            ImportedId = workspace.Import(nameInput.Text, paste.Text);
            DialogResult = DialogResult.OK;
        } catch (Exception ex) { ShowError(ex); }
    }
}

internal sealed class LinkFieldsDialog : TableDialog
{
    private sealed class Address
    {
        internal SketchTable Table;
        internal SketchField Field;
        public override string ToString() { return Table.name + "." + Field.name; }
    }
    private readonly SketchWorkspace workspace;
    private readonly ComboBox from = new ComboBox();
    private readonly ComboBox to = new ComboBox();
    internal string LinkedTableId { get; private set; }

    internal LinkFieldsDialog(SketchWorkspace workspace)
        : base("Link fields", "Choose the field that holds a reference, then the key it points to.", "Link fields", 385)
    {
        this.workspace = workspace;
        AddLabel("Foreign key", 21, 102, 420, 23);
        AddPicker(from, "Foreign key", 128);
        AddLabel("Points to", 21, 169, 420, 23);
        AddPicker(to, "Points to", 195);
        Label hint = AddLabel("If the destination has no primary key, its selected field must contain unique, nonempty values.", 21, 235, 418, 49);
        hint.ForeColor = Studio.Muted;
        from.SelectedIndexChanged += delegate { UpdateTargets(); };
        to.SelectedIndexChanged += delegate { Feedback.Text = ""; Confirm.Enabled = from.SelectedItem != null && to.SelectedItem != null; };
        foreach (SketchTable t in workspace.Document.tables.AsEnumerable().Reverse())
            foreach (SketchField f in t.fields.Where(f => String.IsNullOrEmpty(f.key)))
                from.Items.Add(new Address { Table = t, Field = f });
        Address initial = from.Items.Cast<Address>().FirstOrDefault(a => a.Field.name.EndsWith("_id", StringComparison.OrdinalIgnoreCase));
        if (from.Items.Count > 0) from.SelectedItem = initial ?? from.Items[0];
        else { Confirm.Enabled = false; Feedback.Text = "There are no available source fields."; }
    }

    private void AddPicker(ComboBox box, string label, int top)
    {
        box.AccessibleName = label;
        box.DropDownStyle = ComboBoxStyle.DropDownList;
        Studio.Place(box, 21, top, 419, 29);
        Controls.Add(box);
    }

    private void UpdateTargets()
    {
        Feedback.Text = "";
        to.Items.Clear();
        Address a = from.SelectedItem as Address;
        if (a == null) { Confirm.Enabled = false; return; }
        foreach (SketchTable t in workspace.Document.tables.Where(t => t.id != a.Table.id)) {
            bool hasPk = t.fields.Any(f => f.key == "PK");
            foreach (SketchField f in t.fields.Where(f => hasPk ? f.key == "PK" : String.IsNullOrEmpty(f.key)))
                to.Items.Add(new Address { Table = t, Field = f });
        }
        string stem = a.Field.name.EndsWith("_id", StringComparison.OrdinalIgnoreCase)
            ? a.Field.name.Substring(0, a.Field.name.Length - 3) : "";
        Address preferred = to.Items.Cast<Address>().FirstOrDefault(b => b.Field.name == "id" &&
            (b.Table.name == stem || b.Table.name == stem + "s"));
        if (to.Items.Count > 0) to.SelectedItem = preferred ?? to.Items[0];
        else { Feedback.Text = "Choose another source or import another table."; Confirm.Enabled = false; }
    }

    protected override void Submit()
    {
        Address a = from.SelectedItem as Address, b = to.SelectedItem as Address;
        if (a == null || b == null) return;
        try {
            workspace.Link(a.Table.id, a.Field.name, b.Table.id, b.Field.name);
            LinkedTableId = a.Table.id;
            DialogResult = DialogResult.OK;
        } catch (Exception ex) { ShowError(ex); }
    }
}
