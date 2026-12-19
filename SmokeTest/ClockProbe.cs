// SPDX-License-Identifier: AGPL-3.0-only
using System.Collections;
using FusionMac;
using UnityEngine;
using UnityEngine.Rendering;

public sealed class ClockProbe : MonoBehaviour
{
    IEnumerator Start()
    {
        yield return null;
        var controllers = FindObjectsOfType<SpeedControl>();
        Debug.Log($"Renderer: {SystemInfo.graphicsDeviceType} / {SystemInfo.graphicsDeviceName}");
        if (controllers.Length != 1 || SystemInfo.graphicsDeviceType != GraphicsDeviceType.Metal)
        {
            Debug.LogError("Expected Metal and exactly one speed controller. Count: " + controllers.Length + ".");
            Application.Quit(1);
            yield break;
        }
#if !ENABLE_IL2CPP
        Debug.LogError("Expected IL2CPP.");
        Application.Quit(1);
        yield break;
#else
        var control = controllers[0];
        foreach (float expected in new[] { 0.5f, 1f, 1.5f, 2f, 3f, 4f })
        {
            control.ChangeSpeed(expected < 1 ? -1 : 1);
            yield return null;
            float start = Time.unscaledTime;
            float scaled = Time.time;
            while (Time.unscaledTime - start < 0.4f) yield return null;
            float ratio = (Time.time - scaled) / (Time.unscaledTime - start);
            Debug.Log($"Clock: expected {expected}, measured {ratio:F3}");
            if (Mathf.Abs(ratio - expected) > 0.05f)
            {
                Debug.LogError("Clock mismatch.");
                Application.Quit(1);
                yield break;
            }
        }
        control.enabled = false;
        bool restored = Time.timeScale == 1;
        control.enabled = true;
        Time.timeScale = 0;
        control.ChangeSpeed(1);
        bool paused = Time.timeScale == 0;
        Time.timeScale = 1;
        if (restored && paused) Debug.Log("PASS Metal IL2CPP clock");
        else Debug.LogError("Restore or pause failed.");
        Application.Quit(restored && paused ? 0 : 1);
#endif
    }
}
