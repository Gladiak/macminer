import Foundation

/// Tutti i numeri del bilanciamento in un posto solo.
///
/// Modello (simulazioni e ritmo in `workbook.md`, §5):
/// - Due monete. I **pixel** arrivano a ogni strato rotto e pagano i potenziamenti di scavo
///   (Piccone, Squadra, Carrello, Trivella). Le **gemme** sono rare e pagano quelli speciali
///   (Lanterna, Dinamite, Geologo, Ascensore); arrivano anche dai Contratti della gilda.
/// - Ogni livello aggiunge una quota fissa all'effetto, e ai traguardi (`milestones`) l'effetto raddoppia.
/// - Il costo di un potenziamento cresce solo con il **suo** livello: ripido nei primi
///   `steepLevels` livelli (i primi acquisti arrivano in fretta e poi si diradano), più dolce dopo
///   (niente muro nel lungo periodo).
/// - I pixel di uno strato sono proporzionali ai suoi HP: il reddito dipende dal DPS, non dalla
///   profondità, quindi scendere non "rompe" l'economia.
public enum Balance {
    /// Livelli con la crescita di costo ripida.
    public static let steepLevels = 20

    /// Traguardi: a questi livelli l'effetto di un potenziamento raddoppia (e il piccone cambia materiale).
    public static let milestones: [Int] = Array(stride(from: 25, through: 5000, by: 25))

    /// Danno del colpo del piccone di legno.
    public static let baseDamage = 5.0

    /// HP del primo strato (2 colpi) e crescita per metro.
    public static let hpBase = 10.0
    public static let hpGrowth = 1.045

    /// Blocchi per strato (larghezza del pozzo scavato).
    public static let blocksPerLayer = 3

    /// Probabilità di gemma per blocco: 2% di base, fino a +18% con la Lanterna.
    public static let baseGemChance = 0.02
    public static let lanternMaxBonus = 0.18
    public static let lanternDecay = 0.9

    /// Il valore delle gemme cresce dell'1% per metro di profondità.
    public static let gemDepthBonusPerMeter = 0.01

    /// Dinamite: un'esplosione ogni 30 s.
    public static let dynamiteInterval = 30.0

    /// Colpo manuale: il maggiore tra un colpo di piccone e 1/4 di secondo di DPS.
    public static let manualHitDPSFraction = 0.25

    /// Progresso offline: 8 h di base, +2 h per livello di Ascensore.
    public static let offlineBaseHours = 8.0
    public static let offlineHoursPerElevator = 2.0
    /// Sotto questa assenza non si mostra il "Bentornato".
    public static let offlineReportThreshold = 60.0

    /// Evento "Vena di gemme".
    public static let veinChanceMultiplier = 3.0
    public static let veinDuration = 30.0
    public static let veinIntervalRange: ClosedRange<Double> = 480...900

    /// Contratti della gilda attivi contemporaneamente.
    public static let activeContracts = 3

    /// Strati spaccati singolarmente per tick (con gemme visibili); oltre si passa al calcolo in blocco.
    public static let maxDiscreteLayersPerTick = 40

    public static func hp(depth: Int) -> Big {
        Big(hpBase) * Big.pow(hpGrowth, Double(depth))
    }

    /// Somma degli HP degli strati `depth ..< depth + count` (serie geometrica).
    public static func hpSum(from depth: Int, count: Int) -> Big {
        guard count > 0 else { return .zero }
        let g = hpGrowth
        return hp(depth: depth) * (Big.pow(g, Double(count)) - .one) / (g - 1)
    }

    /// Quanti strati interi si rompono con `damage`, partendo da uno strato intatto a `depth`.
    public static func layersBreakable(damage: Big, from depth: Int) -> Int {
        guard !damage.isZero else { return 0 }
        let x = damage * (hpGrowth - 1) / hp(depth: depth)
        let l = (x + .one).log10
        var n = Int((l / Foundation.log10(hpGrowth)).rounded(.down))
        // Correzione per arrotondamenti al bordo.
        while n > 0 && hpSum(from: depth, count: n) > damage { n -= 1 }
        return max(0, n)
    }

    public static func gemChance(lanternLevel: Int) -> Double {
        baseGemChance + lanternMaxBonus * (1 - pow(lanternDecay, Double(lanternLevel)))
    }

    /// Moltiplicatore di profondità del valore delle gemme.
    public static func gemDepthFactor(_ depth: Int) -> Double {
        1 + gemDepthBonusPerMeter * Double(depth)
    }

    public static func offlineCap(elevatorLevel: Int) -> Double {
        (offlineBaseHours + offlineHoursPerElevator * Double(elevatorLevel)) * 3600
    }
}
