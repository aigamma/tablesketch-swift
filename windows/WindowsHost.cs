using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using System.Web.Script.Serialization;

[assembly: AssemblyTitle("TableSketch")]
[assembly: AssemblyProduct("TableSketch")]
[assembly: AssemblyVersion("1.1.0.0")]

public sealed class SketchField
{
    public string name { get; set; }
    public string type { get; set; }
    public string key { get; set; }
}

public sealed class SketchTable
{
    public string id { get; set; }
    public string name { get; set; }
    public List<SketchField> fields { get; set; }
    public List<List<string>> rows { get; set; }
}

public sealed class SketchLink
{
    public string fromTable { get; set; }
    public string fromField { get; set; }
    public string toTable { get; set; }
    public string toField { get; set; }
}

public sealed class SketchDocument
{
    public List<SketchTable> tables { get; set; }
    public List<SketchLink> links { get; set; }
}

public sealed class SketchResponse
{
    public SketchDocument document { get; set; }
    public string error { get; set; }
    public string selectedId { get; set; }
}

public sealed class SketchWorkspace
{
    private readonly JavaScriptSerializer json = new JavaScriptSerializer { MaxJsonLength = Int32.MaxValue };
    private readonly string savePath;
    public SketchDocument Document { get; private set; }

    public SketchWorkspace(string savePath)
    {
        this.savePath = savePath;
        if (savePath == null || !File.Exists(savePath))
        {
            Document = Run(new { action = "sample" }).document;
            return;
        }
        try
        {
            Document = json.Deserialize<SketchDocument>(File.ReadAllText(savePath, Encoding.UTF8));
            if (Document == null || Document.tables == null || Document.links == null)
                throw new InvalidDataException("Missing tables or relationships.");
        }
        catch (Exception ex)
        {
            throw new InvalidDataException("TableSketch could not read the saved workspace at " + savePath
                + ". Your saved file has been kept. " + ex.Message, ex);
        }
    }

    public string Import(string name, string text)
    {
        SketchResponse result = Run(new { action = "import", document = Document, name = name, text = text });
        Accept(result.document);
        return result.selectedId;
    }

    public void Link(string fromTable, string fromField, string toTable, string toField)
    {
        var request = new { action = "link", document = Document, fromTable, fromField, toTable, toField };
        Accept(Run(request).document);
    }

    private SketchResponse Run(object request)
    {
        string executableFolder = Path.GetDirectoryName(typeof(SketchWorkspace).Assembly.Location);
        string coreFolder = Path.Combine(executableFolder, "core");
        string program = Path.Combine(coreFolder, "TableSketchCore.exe");
        if (!File.Exists(program))
            throw new FileNotFoundException("Extract the entire TableSketch ZIP, then open TableSketch.exe from the extracted folder.");

        var start = new ProcessStartInfo(program)
        {
            WorkingDirectory = coreFolder,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardInput = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            StandardOutputEncoding = Encoding.UTF8,
            StandardErrorEncoding = Encoding.UTF8
        };
        byte[] input = Encoding.UTF8.GetBytes(json.Serialize(request));
        using (Process process = Process.Start(start))
        {
            var output = process.StandardOutput.ReadToEndAsync();
            var errors = process.StandardError.ReadToEndAsync();
            using (Stream stdin = process.StandardInput.BaseStream)
                stdin.Write(input, 0, input.Length);
            process.WaitForExit();
            string diagnostic = errors.GetAwaiter().GetResult().Trim();
            string reply = output.GetAwaiter().GetResult();
            if (process.ExitCode != 0 || String.IsNullOrWhiteSpace(reply))
                throw new InvalidOperationException("The Swift engine could not complete the request. " + diagnostic);
            var result = json.Deserialize<SketchResponse>(reply);
            if (result != null && !String.IsNullOrEmpty(result.error))
                throw new InvalidOperationException(result.error);
            if (result == null || result.document == null || result.document.tables == null || result.document.links == null)
                throw new InvalidDataException("The Swift engine returned an incomplete workspace.");
            return result;
        }
    }

    private void Accept(SketchDocument next)
    {
        if (savePath != null)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(savePath)));
            string temporary = savePath + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                File.WriteAllText(temporary, json.Serialize(next), new UTF8Encoding(false));
                if (File.Exists(savePath)) File.Replace(temporary, savePath, null);
                else File.Move(temporary, savePath);
            }
            finally
            {
                if (File.Exists(temporary)) File.Delete(temporary);
            }
        }
        Document = next;
    }
}

internal static class WindowsHost
{
    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    [STAThread]
    private static int Main(string[] args)
    {
        bool capture = args.Length == 2 && args[0] == "--screenshot";
        try
        {
            if (args.Length != 0 && !capture) return 2;
            SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            if (capture)
            {
                CaptureSample(args[1]);
                return 0;
            }
            bool first;
            using (var single = new Mutex(true, @"Local\TableSketch.RecordShop", out first))
            {
                if (!first)
                {
                    MessageBox.Show("TableSketch is already open.", "TableSketch");
                    return 0;
                }
                string path = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                                           "TableSketch", "workspace.json");
                using (var form = new WorkspaceForm(new SketchWorkspace(path)))
                    Application.Run(form);
            }
            return 0;
        }
        catch (Exception ex)
        {
            if (capture) Console.Error.WriteLine(ex.ToString());
            else MessageBox.Show(ex.Message, "TableSketch", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static void CaptureSample(string output)
    {
        using (var form = new WorkspaceForm(new SketchWorkspace(null)))
        {
            form.ShowInTaskbar = false;
            form.StartPosition = FormStartPosition.Manual;
            form.Location = new Point(-16000, -16000);
            form.ClientSize = new Size(1280, 800);
            form.Show();
            Application.DoEvents();
            form.Refresh();
            using (var image = new Bitmap(form.Width, form.Height))
            {
                form.DrawToBitmap(image, new Rectangle(Point.Empty, form.Size));
                Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(output)));
                image.Save(output, ImageFormat.Png);
            }
        }
    }
}
