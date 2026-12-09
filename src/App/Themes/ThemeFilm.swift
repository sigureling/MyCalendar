import PaperRecFeature
import SwiftUI

extension Theme {
    static func makeFilm() -> Theme {
        let ink = rgb(0.180, 0.149, 0.125)
        let kodakGold = rgb(0.973, 0.718, 0.231)
        let kodakRed = rgb(0.788, 0.306, 0.231)
        let portraPeach = rgb(0.851, 0.490, 0.341)
        let fujiGreen = rgb(0.255, 0.545, 0.443)
        let fujiTeal = rgb(0.329, 0.565, 0.643)
        let base = rgb(0.957, 0.929, 0.871)
        let frame = rgb(0.992, 0.982, 0.961)
        return Theme(style: .film, isDark: false,
            card: LinearGradient(colors: [base, base], startPoint: .top, endPoint: .bottom), tile: frame,
            outMonthTile: rgb(0.914, 0.882, 0.812), planTile: rgb(0.984, 0.969, 0.937),
            tileBorder: ink.opacity(0.20), outMonthBorder: ink.opacity(0.10),
            windowBorder: ink.opacity(0.50), windowBorderWidth: 1.5,
            windowRadius: 6, tileRadius: 3,

            borderWidth: 0.6,
            tileShadow: ink.opacity(0.12), shadowRadius: 2,
            shadowOffset: CGSize(width: 0, height: 1), outMonthOpacity: 0.55,
            divider: ink.opacity(0.16), restTint: portraPeach.opacity(0.05),
            todayFill: kodakGold.opacity(0.34), todayBorder: kodakRed,
            hover: kodakGold.opacity(0.18), controlFill: ink.opacity(0.06),
            text: ink, secondaryText: rgb(0.459, 0.408, 0.361),
            labelText: rgb(0.318, 0.267, 0.224), doneText: rgb(0.635, 0.592, 0.541),
            timeText: rgb(0.353, 0.290, 0.239), timeTagFill: ink.opacity(0.06),
            faint: ink.opacity(0.12), weekend: portraPeach,
            missed: kodakRed, done: fujiGreen,
            accent: kodakRed, onAccent: frame,
            popoverBackground: base, sunFlat: kodakGold,
            cloudFlat: rgb(0.86, 0.85, 0.82), cloudOvercast: rgb(0.72, 0.72, 0.70),
            cloudStorm: rgb(0.50, 0.52, 0.55), fogBand: rgb(0.80, 0.80, 0.77),
            rainDrop: fujiTeal, snowFlake: rgb(0.70, 0.82, 0.86),
            bolt: kodakGold,
            blush: kodakRed.opacity(0.28),
            sunrise: SunTone(disc: Gradient(colors: [rgb(0.98, 0.86, 0.55), kodakGold]),
                ray: rgb(0.90, 0.62, 0.32), water: rgb(0.95, 0.80, 0.58),
                glow: kodakGold.opacity(0.32), ink: rgb(0.58, 0.40, 0.22)
            ),
            sunset: SunTone(disc: Gradient(colors: [rgb(0.97, 0.72, 0.52), kodakRed]), ray: kodakRed, water: rgb(0.93, 0.68, 0.56),
                glow: portraPeach.opacity(0.28), ink: rgb(0.62, 0.30, 0.24)
            ),
            railTone: kodakRed, headerChip: kodakGold.opacity(0.42),
            railBlock: frame, railBorder: ink.opacity(0.40),
            railDoneBorder: fujiGreen.opacity(0.35), dockRing: ink.opacity(0.40),
            tickHour: ink.opacity(0.08), tickMajorHour: ink.opacity(0.22),
            cozyWall: LinearGradient(colors: [rgb(0.953, 0.918, 0.851), rgb(0.914, 0.871, 0.792)], startPoint: .top, endPoint:
                .bottom), cozyNight: Gradient(colors: [rgb(0.25, 0.30, 0.36), rgb(0.40, 0.42, 0.48)]),
            cozyFrame: rgb(0.40, 0.34, 0.29), cozySill: rgb(0.66, 0.52, 0.38),
            cozyMoon: rgb(0.98, 0.91, 0.70), cozyDay: Gradient(colors: [rgb(0.64, 0.78, 0.82), rgb(0.88, 0.92, 0.89)]),
            cozySun: kodakGold, cozyRain: rgb(0.66, 0.80, 0.86),
            cozyMug: kodakRed, cozySteam: .white.opacity(0.85),
            cozyPot: rgb(0.72, 0.48, 0.34), cozyLeaf: fujiGreen,
            cozyShadow: ink.opacity(0.10),
            titleDesign: .rounded,
            bodyDesign: .rounded,
            titleWeight: .bold,
            labelTracking: 1.2, weekTracking: 1.8
        )
    }
}

extension PaperTheme {
    static let film = PaperTheme(isDark: false, paperColor: fixed(0.957, 0.929, 0.871), cardColor: fixed(0.992, 0.982, 0.961),
        shelfColor: fixed(0.914, 0.882, 0.812),
        inkColor: fixed(0.180, 0.149, 0.125),
        accentColor: fixed(0.788, 0.306, 0.231),
        sealColor: fixed(0.973, 0.718, 0.231),
        titleDesign: .rounded, bodyDesign: .rounded, monoDesign: .monospaced,
        radius: 4, cardRadius: 4, borderWidth: 1, shadowOpacity: 0.12, shadowRadius: 3, shadowOffset: CGSize(width: 0, height: 1)
    )
}
