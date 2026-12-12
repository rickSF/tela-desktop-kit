using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Web.Script.Serialization;

class TelaShim
{
    static string Q(string s)
    {
        if (s.Length == 0) return "\"\"";
        bool need = s.IndexOf(' ') >= 0 || s.IndexOf('\t') >= 0 || s.IndexOf('"') >= 0;
        if (!need) return s;
        var sb = new StringBuilder("\"");
        int bs = 0;
        foreach (char c in s)
        {
            if (c == '\\') { bs++; continue; }
            if (c == '"')
            {
                sb.Append('\\', bs * 2 + 1).Append('"');
                bs = 0;
                continue;
            }
            sb.Append('\\', bs).Append(c);
            bs = 0;
        }
        sb.Append('\\', bs * 2).Append('"');
        return sb.ToString();
    }

    static Dictionary<string, object> AsDict(object o)
    {
        return o as Dictionary<string, object>;
    }

    // Build a storyboard JSON from the job record when the workbench used inline shots.
    // The desktop UI only passes --prompt for inline storyboards; the engine needs --shots @file.
    static bool TryBuildInlineStoryboard(string promptPath, List<string> into)
    {
        try
        {
            var assets = Path.GetDirectoryName(Path.GetFullPath(promptPath));
            if (assets == null) return false;
            var jobDir = Path.GetDirectoryName(assets);
            if (jobDir == null) return false;
            var jobFile = Path.Combine(jobDir, "job.json");
            if (!File.Exists(jobFile)) return false;

            var ser = new JavaScriptSerializer();
            ser.MaxJsonLength = 64 * 1024 * 1024;
            var rec = AsDict(ser.DeserializeObject(File.ReadAllText(jobFile, Encoding.UTF8)));
            if (rec == null) return false;
            string mode = rec.ContainsKey("mode") ? (rec["mode"] as string) : null;
            if (mode != "storyboard") return false;

            var spec = AsDict(rec.ContainsKey("spec") ? rec["spec"] : null);
            var sb = spec == null ? null : AsDict(spec.ContainsKey("storyboard") ? spec["storyboard"] : null);
            if (sb == null) return false;
            var raw = sb.ContainsKey("shots") ? sb["shots"] as IList : null;
            if (raw == null || raw.Count == 0) return false;

            var shots = new List<Dictionary<string, object>>();
            for (int i = 0; i < raw.Count; i++)
            {
                var s = AsDict(raw[i]);
                if (s == null) continue;
                var shot = new Dictionary<string, object>();
                shot["prompt"] = s.ContainsKey("prompt") ? s["prompt"] : "";
                shot["seconds"] = s.ContainsKey("seconds") ? s["seconds"] : 5;
                shot["chain"] = s.ContainsKey("chain") ? s["chain"] : (i > 0);
                // preserve optional per-shot fields if present
                foreach (string k in new[] { "seed", "noise", "duration", "frames" })
                    if (s.ContainsKey(k)) shot[k] = s[k];
                shots.Add(shot);
            }
            if (shots.Count == 0) return false;

            var board = new Dictionary<string, object>();
            board["shots"] = shots;
            var boardPath = Path.Combine(assets, "storyboard.json");
            File.WriteAllText(boardPath, ser.Serialize(board), new UTF8Encoding(false));

            into.Add("--shots");
            into.Add("@" + boardPath);
            Console.Error.WriteLine("tela shim: inline storyboard -> " + boardPath + " (" + shots.Count + " shots)");
            return true;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("tela shim: inline storyboard failed: " + ex.Message);
            return false;
        }
    }

    static int Main(string[] args)
    {
        var dir = AppDomain.CurrentDomain.BaseDirectory;
        var engine = Path.Combine(dir, "tela-engine.exe");
        if (!File.Exists(engine))
        {
            Console.Error.WriteLine("tela shim: engine binary missing: " + engine);
            return 127;
        }

        bool hasShots = false;
        string promptPath = null;
        for (int i = 0; i < args.Length; i++)
        {
            if (args[i] == "--shots" || args[i].StartsWith("--shots=")) hasShots = true;
            if (args[i] == "--prompt" && i + 1 < args.Length)
            {
                string v = args[i + 1];
                if (v.StartsWith("@")) promptPath = v.Substring(1);
                else if (v.Length > 0) promptPath = null;
            }
            else if (args[i].StartsWith("--prompt="))
            {
                string v = args[i].Substring("--prompt=".Length);
                if (v.StartsWith("@")) promptPath = v.Substring(1);
            }
        }

        var list = new List<string>();
        bool built = false;
        bool promptFileMode = promptPath != null && File.Exists(promptPath);
        for (int i = 0; i < args.Length; i++)
        {
            string a = args[i];
            bool isPrompt = a == "--prompt" || a.StartsWith("--prompt=");
            if (isPrompt && (hasShots || promptFileMode))
            {
                if (!hasShots && promptFileMode && !built)
                {
                    built = TryBuildInlineStoryboard(promptPath, list);
                }
                if (hasShots || built)
                {
                    if (a == "--prompt") i++;
                    continue;
                }
            }
            list.Add(a);
        }

        if (!hasShots && promptPath != null && File.Exists(promptPath) && !built && list.Contains("--shots") == false)
        {
            // Storyboard mode with inline shots but the record could not be read: fail loudly instead of rendering a single clip.
            try
            {
                var assets = Path.GetDirectoryName(Path.GetFullPath(promptPath));
                var jobDir = assets == null ? null : Path.GetDirectoryName(assets);
                var jobFile = jobDir == null ? null : Path.Combine(jobDir, "job.json");
                if (jobFile != null && File.Exists(jobFile))
                {
                    var ser = new JavaScriptSerializer();
                    ser.MaxJsonLength = 64 * 1024 * 1024;
                    var rec = AsDict(ser.DeserializeObject(File.ReadAllText(jobFile, Encoding.UTF8)));
                    string mode = rec != null && rec.ContainsKey("mode") ? (rec["mode"] as string) : null;
                    if (mode == "storyboard")
                    {
                        Console.Error.WriteLine("tela shim: storyboard mode needs shots, but the job record has none");
                        return 128;
                    }
                }
            }
            catch { }
        }

        var psi = new ProcessStartInfo();
        psi.FileName = engine;
        psi.Arguments = string.Join(" ", list.ConvertAll(Q).ToArray());
        psi.UseShellExecute = false;
        psi.WorkingDirectory = Directory.GetCurrentDirectory();
        try
        {
            using (var p = Process.Start(psi))
            {
                p.WaitForExit();
                return p.ExitCode;
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("tela shim: " + ex.Message);
            return 126;
        }
    }
}
