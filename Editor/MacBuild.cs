// SPDX-License-Identifier: AGPL-3.0-only
using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;
#if UNITY_2022_3_OR_NEWER
using UnityEditor.Build;
using UnityEngine.Rendering;
#endif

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
#if UNITY_2022_3_OR_NEWER
            var standalone = NamedBuildTarget.Standalone;
            var backend = PlayerSettings.GetScriptingBackend(standalone);
            var autoGraphics = PlayerSettings.GetUseDefaultGraphicsAPIs(target);
            var graphics = PlayerSettings.GetGraphicsAPIs(target);
            var compiler = PlayerSettings.GetIl2CppCompilerConfiguration(standalone);
#endif
            try
            {
                EditorUserBuildSettings.SetPlatformSettings(group, platform, key, "ARM64");
#if UNITY_2022_3_OR_NEWER
                PlayerSettings.SetScriptingBackend(standalone, ScriptingImplementation.IL2CPP);
                PlayerSettings.SetIl2CppCompilerConfiguration(standalone, Il2CppCompilerConfiguration.Release);
                PlayerSettings.SetUseDefaultGraphicsAPIs(target, false);
                PlayerSettings.SetGraphicsAPIs(target, new[] { GraphicsDeviceType.Metal });
#endif
                var report = BuildPipeline.BuildPlayer(scenes, output, target, BuildOptions.None);
                if (report.summary.result != BuildResult.Succeeded)
                    throw new InvalidOperationException("Player build failed: " + report.summary.result);
                VerifyArm64(output);
                Debug.Log("Apple Silicon player: " + output);
            }
            finally
            {
                EditorUserBuildSettings.SetPlatformSettings(group, platform, key, previous);
#if UNITY_2022_3_OR_NEWER
                PlayerSettings.SetGraphicsAPIs(target, graphics);
                PlayerSettings.SetUseDefaultGraphicsAPIs(target, autoGraphics);
                PlayerSettings.SetIl2CppCompilerConfiguration(standalone, compiler);
                PlayerSettings.SetScriptingBackend(standalone, backend);
#endif
            }
        }

        static void VerifyArm64(string output)
        {
            string executable = Directory.GetFiles(Path.Combine(output, "Contents/MacOS")).Single();
            var args = new System.Diagnostics.ProcessStartInfo("/usr/bin/lipo",
                "\"" + executable + "\" -verify_arch arm64") { UseShellExecute = false };
            using (var check = System.Diagnostics.Process.Start(args))
            {
                check.WaitForExit();
                if (check.ExitCode != 0) throw new InvalidOperationException("Missing arm64 executable.");
            }
        }
    }
}
