pragma Singleton
import QtQuick

QtObject {
    id: theme

    // false = Medical Red & White (Mặc định), true = Clinical Dark Mode
    property bool darkMode: false

    function toggle() {
        darkMode = !darkMode
    }

    // ==================== NỀN & THẺ (SURFACES) ====================
    readonly property color bgPrimary:      darkMode ? "#0B1120" : "#F4F6F9"
    readonly property color bgCard:         darkMode ? "#131C31" : "#FFFFFF"
    readonly property color bgCardAlt:      darkMode ? "#1B2640" : "#F8FAFC"
    readonly property color bgViewport:     darkMode ? "#070B14" : "#111827" // Nền khung camera luôn tối để nổi xương
    readonly property color borderSubtle:   darkMode ? "#263452" : "#E2E8F0"
    readonly property color borderStrong:   darkMode ? "#334155" : "#CBD5E1"

    // ==================== CHỮ (TYPOGRAPHY) ====================
    readonly property color textPrimary:    darkMode ? "#F1F5F9" : "#0F172A"
    readonly property color textSecondary:  darkMode ? "#CBD5E1" : "#334155"
    readonly property color textMuted:      darkMode ? "#94A3B8" : "#64748B"

    // ==================== MÀU NHẤN Y TẾ (MEDICAL ACCENTS) ====================
    readonly property color medicalRed:     darkMode ? "#EF4444" : "#DC2626"
    readonly property color medicalRedDark: darkMode ? "#B91C1C" : "#991B1B"
    readonly property color medicalRedSoft: darkMode ? "#3B1219" : "#FEF2F2"
    readonly property color medicalRedBdr:  darkMode ? "#7F1D1D" : "#FECACA"

    readonly property color accentPrimary:  darkMode ? "#38BDF8" : "#DC2626" // Đỏ y tế ở Light, Cyan ở Dark
    readonly property color accentInfo:     darkMode ? "#38BDF8" : "#0284C7"
    readonly property color accentInfoSoft: darkMode ? "#0C2D48" : "#F0F9FF"

    readonly property color statusGreen:    darkMode ? "#10B981" : "#059669"
    readonly property color statusGreenSoft:darkMode ? "#0D332B" : "#ECFDF5"
    readonly property color statusAmber:    darkMode ? "#F59E0B" : "#D97706"
    readonly property color statusAmberSoft:darkMode ? "#3A250A" : "#FFFBEB"
}