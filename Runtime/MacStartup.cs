// SPDX-License-Identifier: AGPL-3.0-only
using UnityEngine;
using UnityEngine.SceneManagement;

namespace FusionMac
{
    static class MacStartup
    {
        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Register()
        {
            if (Application.platform != RuntimePlatform.OSXPlayer) return;
            SceneManager.sceneLoaded -= Attach;
            SceneManager.sceneLoaded += Attach;
            Attach(SceneManager.GetActiveScene(), LoadSceneMode.Single);
        }

        static void Attach(Scene scene, LoadSceneMode mode)
        {
            if (mode != LoadSceneMode.Single || Object.FindObjectOfType<SpeedControl>() != null)
                return;
            new GameObject("Mac Speed Controls").AddComponent<SpeedControl>();
        }
    }
}
