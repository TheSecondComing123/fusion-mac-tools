// SPDX-License-Identifier: AGPL-3.0-only
using UnityEngine;

namespace FusionMac
{
    public sealed class SpeedControl : MonoBehaviour
    {
        readonly SpeedState speed = new SpeedState();
        float showUntil;
        string label;

        internal void ChangeSpeed(int direction)
        {
            float current = Time.timeScale;
            float next = speed.Change(current, direction);
            if (next != current) Time.timeScale = next;
            label = "Speed  " + Time.timeScale.ToString("0.##") + "×";
            showUntil = Time.realtimeSinceStartup + 1.5f;
        }

        void OnGUI()
        {
            var e = Event.current;
            if (e.type == EventType.KeyDown && e.alt && !e.command && !e.control &&
                GUIUtility.keyboardControl == 0 && Application.isFocused)
            {
                int direction;
                switch (e.keyCode)
                {
                    case KeyCode.LeftArrow: direction = -1; break;
                    case KeyCode.RightArrow: direction = 1; break;
                    case KeyCode.DownArrow: direction = 0; break;
                    default: return;
                }
                ChangeSpeed(direction);
                e.Use();
            }
            if (e.type == EventType.Repaint && Time.realtimeSinceStartup < showUntil)
                GUI.Box(new Rect(12, 12, 140, 28), label);
        }

        void OnApplicationFocus(bool focused)
        {
            if (!focused) Release();
        }

        void OnDisable() { Release(); }

        void Release()
        {
            showUntil = 0;
            float current = Time.timeScale;
            float restored = speed.Change(current, 0);
            if (restored != current) Time.timeScale = restored;
        }
    }
}
