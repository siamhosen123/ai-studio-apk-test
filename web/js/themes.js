export const CYNTRIA_PALETTES = [
  {
    id: 0,
    name: "Cyntria Aurora",
    description: "Midnight slate with electric cyan & royal blue",
    isDark: true,
    bg: "#080B12",
    surface: "#0C101D",
    surfaceVariant: "#131A2D",
    card: "#0F1524",
    border: "#1E293B",
    accent: "#06B6D4",
    accentDark: "#2563EB",
    accentSoft: "#0E2A3A",
    textPrimary: "#F8FAFC",
    textSecondary: "#94A3B8",
    textMuted: "#64748B",
    chipBg: "#131A2D",
    chipBorder: "#22304A"
  },
  {
    id: 1,
    name: "Cinema",
    description: "Deep black with classic cinema red",
    isDark: true,
    bg: "#0E0C0D",
    surface: "#171415",
    surfaceVariant: "#221D1E",
    card: "#1C1819",
    border: "#2F2829",
    accent: "#E50914",
    accentDark: "#B00610",
    accentSoft: "#3A1416",
    textPrimary: "#F5F2F2",
    textSecondary: "#B3AAAB",
    textMuted: "#7D7476",
    chipBg: "#221D1E",
    chipBorder: "#3A3233"
  },
  {
    id: 2,
    name: "Midnight",
    description: "Navy night with electric blue",
    isDark: true,
    bg: "#0B0F1A",
    surface: "#121828",
    surfaceVariant: "#1A2238",
    card: "#161D2F",
    border: "#26304A",
    accent: "#3B82F6",
    accentDark: "#1D4ED8",
    accentSoft: "#14234A",
    textPrimary: "#EEF2FF",
    textSecondary: "#A6B0C8",
    textMuted: "#6F7A94",
    chipBg: "#1A2238",
    chipBorder: "#2A3552"
  },
  {
    id: 3,
    name: "Emerald",
    description: "Dark forest with fresh green",
    isDark: true,
    bg: "#0A110E",
    surface: "#101A15",
    surfaceVariant: "#16241D",
    card: "#14201A",
    border: "#22342B",
    accent: "#10B981",
    accentDark: "#047857",
    accentSoft: "#0F2A20",
    textPrimary: "#ECFDF5",
    textSecondary: "#A3B8AE",
    textMuted: "#6B8076",
    chipBg: "#16241D",
    chipBorder: "#26392F"
  },
  {
    id: 4,
    name: "Sunset",
    description: "Warm dusk with glowing orange",
    isDark: true,
    bg: "#120D0A",
    surface: "#1B1410",
    surfaceVariant: "#261C16",
    card: "#211813",
    border: "#3A2A20",
    accent: "#F97316",
    accentDark: "#C2410C",
    accentSoft: "#3A1E0E",
    textPrimary: "#FFF4EC",
    textSecondary: "#C2AFA3",
    textMuted: "#8A766A",
    chipBg: "#261C16",
    chipBorder: "#3E2E24"
  },
  {
    id: 5,
    name: "Royal",
    description: "Velvet dark with royal purple",
    isDark: true,
    bg: "#0F0B16",
    surface: "#171122",
    surfaceVariant: "#211932",
    card: "#1C1529",
    border: "#2F2542",
    accent: "#A855F7",
    accentDark: "#7E22CE",
    accentSoft: "#2A1645",
    textPrimary: "#F5EEFF",
    textSecondary: "#B6A9C8",
    textMuted: "#7D7092",
    chipBg: "#211932",
    chipBorder: "#352A4A"
  },
  {
    id: 6,
    name: "Daylight",
    description: "Bright warm paper, ink text and red accents",
    isDark: false,
    bg: "#FBF7F6",
    surface: "#FFFFFF",
    surfaceVariant: "#F1EBEA",
    card: "#FFFFFF",
    border: "#E4DCDB",
    accent: "#D70F1B",
    accentDark: "#A80B14",
    accentSoft: "#F9D9DB",
    textPrimary: "#16171B",
    textSecondary: "#5E636E",
    textMuted: "#8D919B",
    chipBg: "#EFE8E7",
    chipBorder: "#D9D0CF"
  }
];

export function applyPalette(index) {
  const p = CYNTRIA_PALETTES[index] || CYNTRIA_PALETTES[0];
  const r = document.documentElement.style;
  r.setProperty("--bg", p.bg);
  r.setProperty("--surface", p.surface);
  r.setProperty("--surface-variant", p.surfaceVariant);
  r.setProperty("--card", p.card);
  r.setProperty("--border", p.border);
  r.setProperty("--accent", p.accent);
  r.setProperty("--accent-dark", p.accentDark);
  r.setProperty("--accent-soft", p.accentSoft);
  r.setProperty("--text-primary", p.textPrimary);
  r.setProperty("--text-secondary", p.textSecondary);
  r.setProperty("--text-muted", p.textMuted);
  r.setProperty("--chip-bg", p.chipBg);
  r.setProperty("--chip-border", p.chipBorder);
  r.setProperty("--glass-bg", p.isDark ? "rgba(15, 21, 36, 0.72)" : "rgba(255, 255, 255, 0.86)");
  document.documentElement.dataset.theme = p.isDark ? "dark" : "light";
  const meta = document.querySelector('meta[name="theme-color"]');
  if (meta) meta.setAttribute("content", p.bg);
  return p;
}
