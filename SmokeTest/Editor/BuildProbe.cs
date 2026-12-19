// SPDX-License-Identifier: AGPL-3.0-only
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

public static class BuildProbe
{
    public static void Run()
    {
        const string path = "Assets/Probe.unity";
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        var camera = new GameObject("Probe").AddComponent<Camera>();
        camera.clearFlags = CameraClearFlags.SolidColor;
        camera.backgroundColor = new Color(0.08f, 0.14f, 0.18f);
        camera.gameObject.AddComponent<ClockProbe>();
        EditorSceneManager.SaveScene(scene, path);
        EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(path, true) };
        PlayerSettings.fullScreenMode = FullScreenMode.Windowed;
        PlayerSettings.defaultScreenWidth = 640;
        PlayerSettings.defaultScreenHeight = 360;
        PlayerSettings.runInBackground = true;
        FusionMac.MacBuild.Run();
    }
}
