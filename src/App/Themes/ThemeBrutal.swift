import PaperRecFeature
import SwiftUI

extension Theme {
    static func makeBrutal() -> Theme {
        let ink = rgb(0.102, 0.100, 0.098)
        let slab = LinearGradient(colors: [rgb(0.818, 0.812, 0.790), rgb(0.778, 0.773, 0.752)],
                                  startPoint: .top, endPoint: .bottom)
        let panel = rgb(0.918, 0.912, 0.892)
        let frieze = rgb(0.878, 0.872, 0.850)
        let recess = rgb(0.742, 0.736, 0.715)
        let chalk = rgb(0.958, 0.954, 0.942)
        let sovietRed = rgb(0.780, 0.145, 0.125)
        let utopiaGold = rgb(0.885, 0.675, 0.195)
        let kosmosBlue = rgb(0.205, 0.355, 0.495)
        let patina = rgb(0.195, 0.455, 0.345)
        let rust = rgb(0.735, 0.165, 0.145)
        let popover = rgb(0.865, 0.859, 0.838)
        return Theme(style: .brutal, isDark: false, card: slab, tile: panel,
            outMonthTile: recess, planTile: frieze,
            tileBorder: ink.opacity(0.74), outMonthBorder: ink.opacity(0.28),
            windowBorder: ink.opacity(0.92), windowBorderWidth: 1.5,
            windowRadius: 2, tileRadius: 0,

            borderWidth: 1,
            tileShadow: ink.opacity(0.50), shadowRadius: 0,
            shadowOffset: CGSize(width: 2.5, height: 2.5), outMonthOpacity: 0.64,
            divider: ink.opacity(0.25), restTint: sovietRed.opacity(0.035),
            todayFill: utopiaGold.opacity(0.26), todayBorder: sovietRed,
            hover: utopiaGold.opacity(0.14), controlFill: ink.opacity(0.07),
            text: ink, secondaryText: rgb(0.365, 0.360, 0.348),
            labelText: rgb(0.155, 0.152, 0.148), doneText: rgb(0.535, 0.530, 0.515),
            timeText: rgb(0.255, 0.275, 0.295), timeTagFill: ink.opacity(0.08),
            faint: ink.opacity(0.18), weekend: rust,
            missed: sovietRed, done: patina,
            accent: sovietRed, onAccent: chalk,
            popoverBackground: popover, sunFlat: utopiaGold,
            cloudFlat: rgb(0.78, 0.77, 0.74), cloudOvercast: rgb(0.60, 0.60, 0.58),
            cloudStorm: rgb(0.35, 0.37, 0.40), fogBand: rgb(0.70, 0.70, 0.67),
            rainDrop: kosmosBlue, snowFlake: rgb(0.74, 0.80, 0.84),
            bolt: utopiaGold,
            blush: sovietRed.opacity(0.28),
            sunrise: SunTone(disc: Gradient(colors: [rgb(0.95, 0.80, 0.36), utopiaGold]),
                ray: sovietRed, water: rgb(0.84, 0.72, 0.52),
                glow: utopiaGold.opacity(0.30), ink: ink
            ),
            sunset: SunTone(disc: Gradient(colors: [utopiaGold, sovietRed]),
                ray: sovietRed, water: rgb(0.80, 0.56, 0.48),
                glow: sovietRed.opacity(0.22), ink: ink
            ),
            railTone: kosmosBlue, headerChip: utopiaGold.opacity(0.42),
            railBlock: chalk, railBorder: ink.opacity(0.72),
            railDoneBorder: patina.opacity(0.48), dockRing: ink.opacity(0.76),
            tickHour: ink.opacity(0.09), tickMajorHour: ink.opacity(0.30),
            cozyWall: LinearGradient(colors: [rgb(0.848, 0.840, 0.815), rgb(0.785, 0.778, 0.752)],
                                     startPoint: .top, endPoint: .bottom),
            cozyNight: Gradient(colors: [rgb(0.14, 0.18, 0.24), rgb(0.28, 0.33, 0.40)]),
            cozyFrame: ink, cozySill: rgb(0.55, 0.53, 0.49),
            cozyMoon: rgb(0.96, 0.88, 0.62),
            cozyDay: Gradient(colors: [rgb(0.56, 0.67, 0.74), rgb(0.82, 0.83, 0.80)]),
            cozySun: utopiaGold, cozyRain: rgb(0.70, 0.80, 0.86),
            cozyMug: sovietRed, cozySteam: chalk.opacity(0.90),
            cozyPot: rust, cozyLeaf: patina,
            cozyShadow: ink.opacity(0.25),
            titleDesign: .monospaced,
            bodyDesign: .default,
            titleWeight: .black,
            labelTracking: 1.5, weekTracking: 2.2
        )
    }
}

extension PaperTheme {
    static let brutal = PaperTheme(isDark: false,
        paperColor: fixed(0.818, 0.812, 0.790),
        cardColor: fixed(0.918, 0.912, 0.892),
        shelfColor: fixed(0.742, 0.736, 0.715),
        inkColor: fixed(0.102, 0.100, 0.098),
        accentColor: fixed(0.780, 0.145, 0.125),
        sealColor: fixed(0.885, 0.675, 0.195),
        titleDesign: .monospaced, bodyDesign: .default, monoDesign: .monospaced,
        radius: 0, cardRadius: 1, borderWidth: 1.25, shadowOpacity: 0.48, shadowRadius: 0,
        shadowOffset: CGSize(width: 2.5, height: 2.5)
    )
}
