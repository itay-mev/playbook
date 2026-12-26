using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;
using System.Reflection;

internal static class Program
{
    [STAThread]
    static void Main(string[] args)
    {
        ApplicationConfiguration.Initialize();
        var check = args.Length == 2 && args[0] == "--snapshot";
        using var form = new Form
        {
            Text = "Playbook",
            BackColor = Color.FromArgb(8, 19, 30),
            ClientSize = new Size(1280, 720),
            MinimumSize = new Size(960, 580),
            StartPosition = check ? FormStartPosition.Manual : FormStartPosition.CenterScreen,
            ShowInTaskbar = !check
        };
        if (check) form.Location = new Point(-4000, -3000);
        var view = new WebView2 { Dock = DockStyle.Fill, DefaultBackgroundColor = form.BackColor };
        form.Controls.Add(view);
        var data = check ? Path.GetDirectoryName(Path.GetFullPath(args[1])) :
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Playbook", "Courtside");
        var files = Path.Combine(data, "app");
        form.Shown += async (_, _) =>
        {
            try
            {
                Directory.CreateDirectory(files);
                using (var source = Assembly.GetExecutingAssembly().GetManifestResourceStream("game.html"))
                using (var target = File.Create(Path.Combine(files, "index.html")))
                    await source.CopyToAsync(target);
                var env = await CoreWebView2Environment.CreateAsync(null, Path.Combine(data, "profile"));
                await view.EnsureCoreWebView2Async(env);
                var browser = view.CoreWebView2;
                browser.Settings.AreDefaultContextMenusEnabled = false;
                browser.Settings.IsZoomControlEnabled = false;
                browser.Settings.AreBrowserAcceleratorKeysEnabled = false;
                browser.SetVirtualHostNameToFolderMapping("court.playbook.local", files, CoreWebView2HostResourceAccessKind.Deny);
                browser.WebMessageReceived += (_, message) =>
                {
                    var command = message.TryGetWebMessageAsString();
                    if (command == "exit")
                    {
                        form.BeginInvoke(new Action(form.Close));
                        return;
                    }
                    if (command != "fullscreen") return;
                    if (form.FormBorderStyle == FormBorderStyle.None) {
                        form.WindowState = FormWindowState.Normal;
                        form.FormBorderStyle = FormBorderStyle.Sizable;
                    } else {
                        form.WindowState = FormWindowState.Normal;
                        form.FormBorderStyle = FormBorderStyle.None;
                        form.WindowState = FormWindowState.Maximized;
                    }
                    browser.PostWebMessageAsJson(form.FormBorderStyle == FormBorderStyle.None ? "true" : "false");
                };
                browser.Navigate("https://court.playbook.local/index.html");
                if (!check) { view.Focus(); return; }
                for (int i=0; i<100; ++i)
                {
                    await Task.Delay(150);
                    if(await browser.ExecuteScriptAsync("!!document.querySelector('.home [data-do=campaign]')") != "true") continue;
                    await Task.Delay(550);
                    using var shot = File.Create(args[1]);
                    await browser.CapturePreviewAsync(CoreWebView2CapturePreviewImageFormat.Png, shot);
                    // Exercise the same Exit command as a player after capturing the title screen.
                    await browser.ExecuteScriptAsync("document.querySelector('.home [data-do=exit]').click()");
                    await Task.Delay(3000);
                    if (!form.IsDisposed) throw new TimeoutException("Exit did not close Playbook.");
                    return;
                }
                throw new TimeoutException("Playbook startup timed out.");
            }
            catch (Exception error)
            {
                if (check) File.WriteAllText(args[1]+".log", error.ToString());
                else MessageBox.Show(form, error.Message, "Playbook");
                Environment.ExitCode = 1;
                form.Close();
            }
        };
        Application.Run(form);
    }
}
