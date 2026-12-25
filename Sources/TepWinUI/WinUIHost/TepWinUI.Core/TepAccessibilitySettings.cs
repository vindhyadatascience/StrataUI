namespace TepWinUI.Core;

/// <summary>What a person has set up to use the PC more easily: AccessibilitySettings in Swift, with the same values.</summary>
[Flags]
public enum TepAccessibilitySettings
{
    None = 0,
    ScreenReader = 1,
    ReduceMotion = 2,
    IncreaseContrast = 4,
}
