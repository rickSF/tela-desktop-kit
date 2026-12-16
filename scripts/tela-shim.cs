using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

// tela.exe forwarding shim (portable bundle).
// Chrome-free wrapper around tela-engine.exe:
//   1. Keeps the bundle portable (engine binary is tela-engine.exe next to this shim).
//   2. Storyboard help for Tela Desktop 0.11.x + tela 0.5.22:
//      The workbench shows the editable "镜头1（5s）：..." prompt text, while the job record
//      carries a stale `storyboard.shots` array (e.g. after 一键复现 from the library).
//      When the job spec is a file-sourced storyboard (source != "inline"), this shim re-parses
//      the prompt text into shots and rewrites <jobDir>\assets\storyboard.json before the
//      engine reads it, so edits made in the workbench prompt box (lines and (5s) durations)
//      really take effect. Inline storyboards created in 工具 -> 故事板 are left untouched.
//   3. Legacy (<= Tela Desktop 0.4.1) inline storyboard jobs passed --prompt only; those are
//      still converted to --shots @storyboard.json if such a job ever shows up.
// Set TELA_SHIM_DEBUG=1 to print the resolved arguments / storyboard summary and exit 0.
class TelaShim
{
    static readonly Regex ShotHeader = new Regex(
        @"镜头\s*\d+\s*(?:[（(]\s*(?<sec>\d+(?:\.\d+)?)\s*(?:s|S|秒)?\s*[）)])?\s*[：:]",
        RegexOptions.Compiled);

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

    static Dictionary<string, object> AsDict(object o) { return o as Dictionary<string, object>; }
    static IList AsList(object o) { return o as IList; }

    static JavaScriptSerializer NewSerializer()
    {
        var ser = new JavaScriptSerializer();
        ser.MaxJsonLength = 64 * 1024 * 1024;
        return ser;
    }

    static Dictionary<string, object> JobSpec(string jobDir, out string mode)
    {
        mode = null;
        try
        {
            var jobFile = Path.Combine(jobDir, "job.json");
            if (!File.Exists(jobFile)) return null;
            var rec = AsDict(NewSerializer().DeserializeObject(File.ReadAllText(jobFile, Encoding.UTF8)));
            if (rec == null) return null;
            mode = rec.ContainsKey("mode") ? (rec["mode"] as string) : null;
            return AsDict(rec.ContainsKey("spec") ? rec["spec"] : null);
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("tela shim: cannot read job record: " + ex.Message);
            return null;
        }
    }

    // Parse "镜头1（5s）：..." blocks into shot dictionaries. Returns null when no blocks are found.
    static List<Dictionary<string, object>> ParsePromptText(string text)
    {
        if (string.IsNullOrWhiteSpace(text)) return null;
        var ms = ShotHeader.Matches(text);
        if (ms.Count == 0) return null;
        var list = new List<Dictionary<string, object>>();
        for (int i = 0; i < ms.Count; i++)
        {
            int start = ms[i].Index + ms[i].Length;
            int end = (i + 1 < ms.Count) ? ms[i + 1].Index : text.Length;
            string body = text.Substring(start, end - start).Trim();
            if (body.Length == 0) continue;
            var shot = new Dictionary<string, object>();
            shot["prompt"] = body;
            double sec;
            if (ms[i].Groups["sec"].Success &&
                double.TryParse(ms[i].Groups["sec"].Value, NumberStyles.Float, CultureInfo.InvariantCulture, out sec))
            {
                shot["seconds"] = sec;
            }
            list.Add(shot);
        }
        return list.Count > 0 ? list : null;
    }

    static List<object> MergeParsedWithSpec(List<Dictionary<string, object>> parsed, IList specShots)
    {
        var result = new List<object>();
        for (int i = 0; i < parsed.Count; i++)
        {
            var p = parsed[i];
            var src = (specShots != null && i < specShots.Count) ? AsDict(specShots[i]) : null;
            var shot = new Dictionary<string, object>();
            // keep per-shot extras (seed / prompt_neg / refs / refmods / cfg ...) from the spec shot
            if (src != null)
            {
                foreach (var kv in src)
                {
                    if (kv.Key == "prompt" || kv.Key == "seconds" || kv.Key == "frames" || kv.Key == "chain") continue;
                    shot[kv.Key] = kv.Value;
                }
            }
            shot["prompt"] = p["prompt"];
            if (p.ContainsKey("seconds"))
            {
                shot["seconds"] = p["seconds"];
                shot.Remove("frames");
            }
            else if (src != null && src.ContainsKey("seconds"))
            {
                shot["seconds"] = src["seconds"];
            }
            else if (src != null && src.ContainsKey("frames"))
            {
                shot["frames"] = src["frames"];
            }
            else
            {
                shot["seconds"] = 5;
            }
            bool chain = false;
            if (src != null && src.ContainsKey("chain") && src["chain"] is bool) chain = (bool)src["chain"];
            if (chain) shot["chain"] = true;
            result.Add(shot);
        }
        return result;
    }

    static List<object> CleanSpecShots(IList specShots)
    {
        var result = new List<object>();
        for (int i = 0; i < specShots.Count; i++)
        {
            var s = AsDict(specShots[i]);
            if (s == null) continue;
            var shot = new Dictionary<string, object>();
            foreach (var kv in s)
            {
                if (kv.Key == "chain" && kv.Value is bool && !(bool)kv.Value) continue;
                shot[kv.Key] = kv.Value;
            }
            result.Add(shot);
        }
        return result;
    }

    static string DirOfShotsPath(string shotsPath)
    {
        try
        {
            var full = Path.GetFullPath(shotsPath);
            var parent = Path.GetDirectoryName(full);       // ...\assets
            if (parent == null) return null;
            var grand = Path.GetDirectoryName(parent);      // ...\<jobDir>
            if (grand != null && File.Exists(Path.Combine(grand, "job.json"))) return grand;
            if (File.Exists(Path.Combine(parent, "job.json"))) return parent;
            return grand;
        }
        catch { return null; }
    }

    // Rebuilds the storyboard file for a job whose spec came from "file" source
    // (library 一键复现 etc.) using the prompt text shown in the workbench.
    static void PrepareStoryboardForJob(string shotsPath, bool debug, StringBuilder dbg)
    {
        try
        {
            var jobDir = DirOfShotsPath(shotsPath);
            if (jobDir == null) { dbg.Append("no-job-dir"); return; }
            string mode;
            var spec = JobSpec(jobDir, out mode);
            if (spec == null || mode != "storyboard") { dbg.Append("skip:" + (mode ?? "null")); return; }
            var sb = AsDict(spec.ContainsKey("storyboard") ? spec["storyboard"] : null);
            var prompt = AsDict(spec.ContainsKey("prompt") ? spec["prompt"] : null);
            string source = (sb != null && sb.ContainsKey("source")) ? (sb["source"] as string) : null;
            source = source ?? "";
            var specShots = (sb != null && sb.ContainsKey("shots")) ? AsList(sb["shots"]) : null;
            var ser = NewSerializer();
            List<object> finalShots = null;
            string reason = null;

            if (source != "inline")
            {
                string text = (prompt != null && prompt.ContainsKey("text")) ? (prompt["text"] as string) : null;
                var parsed = ParsePromptText(text);
                if (parsed != null)
                {
                    finalShots = MergeParsedWithSpec(parsed, specShots);
                    reason = "prompt-text";
                }
                else if (specShots != null && specShots.Count > 0)
                {
                    finalShots = CleanSpecShots(specShots);
                    reason = "spec-shots";
                }
            }
            else
            {
                bool missing = !File.Exists(shotsPath) || new FileInfo(shotsPath).Length < 4;
                if (missing && specShots != null && specShots.Count > 0)
                {
                    finalShots = CleanSpecShots(specShots);
                    reason = "inline-spec";
                }
            }

            if (finalShots != null && finalShots.Count > 0)
            {
                var dir = Path.GetDirectoryName(Path.GetFullPath(shotsPath));
                if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
                File.WriteAllText(shotsPath, ser.Serialize(finalShots), new UTF8Encoding(false));
                Console.Error.WriteLine("tela shim: storyboard rebuilt from " + reason + " -> " + finalShots.Count + " shot(s)");
                dbg.Append("rebuilt:" + reason + ":" + finalShots.Count);
                if (debug)
                {
                    try { Console.Error.WriteLine("tela shim: storyboard json = " + ser.Serialize(finalShots)); } catch { }
                }
            }
            else
            {
                dbg.Append("keep-file");
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("tela shim: storyboard rebuild failed: " + ex.Message);
            dbg.Append("error:" + ex.Message);
        }
    }

    // Legacy path (Tela Desktop <= 0.4.1): storyboard job passed --prompt @file without --shots.
    static bool BuildLegacyStoryboard(string promptPath, List<string> into, StringBuilder dbg)
    {
        try
        {
            var assets = Path.GetDirectoryName(Path.GetFullPath(promptPath));
            if (assets == null) return false;
            var jobDir = Path.GetDirectoryName(assets);
            if (jobDir == null) return false;
            string mode;
            var spec = JobSpec(jobDir, out mode);
            if (spec == null || mode != "storyboard") return false;
            var ser = NewSerializer();
            List<object> shots = null;
            var sb = AsDict(spec.ContainsKey("storyboard") ? spec["storyboard"] : null);
            var specShots = (sb != null && sb.ContainsKey("shots")) ? AsList(sb["shots"]) : null;
            if (specShots != null && specShots.Count > 0) shots = CleanSpecShots(specShots);
            if (shots == null || shots.Count == 0)
            {
                string text = File.Exists(promptPath) ? File.ReadAllText(promptPath, Encoding.UTF8) : null;
                var parsed = ParsePromptText(text);
                if (parsed != null) shots = MergeParsedWithSpec(parsed, null);
            }
            if (shots == null || shots.Count == 0) return false;
            var boardPath = Path.Combine(assets, "storyboard.json");
            File.WriteAllText(boardPath, ser.Serialize(shots), new UTF8Encoding(false));
            into.Add("--shots");
            into.Add("@" + boardPath);
            Console.Error.WriteLine("tela shim: legacy inline storyboard -> " + boardPath + " (" + shots.Count + " shots)");
            dbg.Append("legacy-built:" + shots.Count);
            return true;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("tela shim: legacy storyboard failed: " + ex.Message);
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

        bool debug = Environment.GetEnvironmentVariable("TELA_SHIM_DEBUG") == "1";
        var dbg = new StringBuilder();

        bool hasShots = false;
        string shotsPath = null;
        string promptPath = null;
        for (int i = 0; i < args.Length; i++)
        {
            string a = args[i];
            string v = null;
            if (a == "--shots" && i + 1 < args.Length) { hasShots = true; v = args[i + 1]; }
            else if (a.StartsWith("--shots=")) { hasShots = true; v = a.Substring("--shots=".Length); }
            if (v != null && v.StartsWith("@")) shotsPath = v.Substring(1);

            if (a == "--prompt" && i + 1 < args.Length)
            {
                string pv = args[i + 1];
                if (pv.StartsWith("@")) promptPath = pv.Substring(1);
                else if (pv.Length > 0) promptPath = null;
            }
            else if (a.StartsWith("--prompt="))
            {
                string pv = a.Substring("--prompt=".Length);
                if (pv.StartsWith("@")) promptPath = pv.Substring(1);
            }
        }

        // 1) storyboard job submitted with --shots: make sure the shots file matches the spec/prompt.
        if (hasShots && shotsPath != null)
        {
            var jd = DirOfShotsPath(shotsPath);
            if (jd != null && File.Exists(Path.Combine(jd, "job.json")))
                PrepareStoryboardForJob(shotsPath, debug, dbg);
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
                    built = BuildLegacyStoryboard(promptPath, list, dbg);
                }
                if (hasShots || built)
                {
                    if (a == "--prompt") i++;
                    continue;
                }
            }
            list.Add(a);
        }

        // Fail loudly if a storyboard job somehow reaches the engine without shots.
        if (!hasShots && !built && promptPath != null && File.Exists(promptPath))
        {
            try
            {
                var assets = Path.GetDirectoryName(Path.GetFullPath(promptPath));
                var jobDir = assets == null ? null : Path.GetDirectoryName(assets);
                if (jobDir != null)
                {
                    string mode;
                    JobSpec(jobDir, out mode);
                    if (mode == "storyboard")
                    {
                        Console.Error.WriteLine("tela shim: storyboard mode needs shots, but the job record has none");
                        return 128;
                    }
                }
            }
            catch { }
        }

        if (debug)
        {
            Console.WriteLine("SHIM_DEBUG_ARGS=" + string.Join(" ", list.ToArray()));
            Console.WriteLine("SHIM_DEBUG_STORYBOARD=" + dbg.ToString());
            return 0;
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