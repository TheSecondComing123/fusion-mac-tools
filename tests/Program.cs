using System;
using FusionMac;

var speed = new SpeedState();
void Check(float current, int step, float expected)
{
    float result = speed.Change(current, step);
    if (result != expected) throw new Exception($"{current}, {step}: {result} != {expected}");
}

Check(1, 1, 1.5f);
Check(1.5f, 1, 2);
Check(2, 0, 1);
Check(0.8f, -1, 0.5f);
Check(0.5f, 0, 0.8f);
Check(1, -1, 0.5f);
Check(0, 1, 0);
Check(0, 0, 0);
Check(1, 1, 1.5f);
Check(0.2f, 0, 0.2f);
Check(4, 1, 4);
Check(0.25f, -1, 0.25f);
Check(8, -1, 8);
Console.WriteLine("Speed tests passed");
