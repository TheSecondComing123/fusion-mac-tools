// SPDX-License-Identifier: AGPL-3.0-only
using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace FusionMac
{
    public static class MacBuild
    {
        [MenuItem("Build/Apple Silicon Player")]
        public static void Run()
        {
            const BuildTarget target = BuildTarget.StandaloneOSX;
            if (EditorUserBuildSettings.activeBuildTarget != target)
                throw new InvalidOperationException("Switch the active platform to macOS first.");

            var scenes = EditorBuildSettings.scenes.Where(s => s.enabled).Select(s => s.path).ToArray();
            if (scenes.Length == 0 || scenes.Any(path => !File.Exists(path)))
                throw new InvalidOperationException("Check enabled scenes in Build Settings.");

            string folder = Path.GetFullPath("Builds/Mac-" + DateTime.UtcNow.ToString("yyyyMMdd-HHmmss"));
            if (Directory.Exists(folder)) throw new IOException("Build folder exists.");
            Directory.CreateDirectory(folder);
            string output = Path.Combine(folder, "Player.app");
            const string group = "Standalone", platform = "OSXUniversal", key = "Architecture";
            string previous = EditorUserBuildSettings.GetPlatformSettings(group, platform, key);
            try
            {
                EditorUserBuildSettings.SetPlatformSettings(group, platform, key, "ARM64");
                var report = BuildPipeline.BuildPlayer(scenes, output, target, BuildOptions.None);
                if (report.summary.result != BuildResult.Succeeded)
                    throw new InvalidOperationException("Player build failed: " + report.summary.result);
                VerifyArm64(output);
                Debug.Log("Apple Silicon player: " + output);
            }
            finally
            {
                EditorUserBuildSettings.SetPlatformSettings(group, platform, key, previous);
            }
        }

        static void VerifyArm64(string output)
        {
            string executable = Directory.GetFiles(Path.Combine(output, "Contents/MacOS")).Single();
            var args = new System.Diagnostics.ProcessStartInfo("/usr/bin/lipo",
                "-verify_arch arm64 \"" + executable + "\"") { UseShellExecute = false };
            using (var check = System.Diagnostics.Process.Start(args))
            {
                check.WaitForExit();
                if (check.ExitCode != 0) throw new InvalidOperationException("Missing arm64 executable.");
            }
        }
    }
}
