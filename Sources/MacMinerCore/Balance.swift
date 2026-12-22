import Foundation

/// Tutti i numeri del bilanciamento in un posto solo.
///
/// Modello (simulazioni e ritmo in `workbook.md`, §5):
/// - Ogni acquisto, di qualsiasi potenziamento, moltiplica tutti i costi per `costInflation` (ρ).
/// - Ogni livello di un potenziamento "di reddito" moltiplica il reddito al massimo per ρ:
///   così la progressione non può mai esplodere.
/// - Il costo di un potenziamento cresce anche con il proprio livello: `(1 + livello)^ownCostPower`.
///   Questo spinge a diversificare e fa crescere le attese tra acquisti come √tempo (mai un muro).
/// - Il valore di una gemma è proporzionale agli HP del blocco: il reddito dipende dal DPS,
///   non dalla profondità, quindi scendere non "rompe" l'economia.
public enum Balance {
    /// ρ: inflazione globale dei costi per acquisto e guadagno massimo per livello.
    public static let costInflation = 1.05
    public static let ownCostPower = 0.5

    /// Danno del primo colpo di piccone. Parte da 100 (non da 1) perché ogni acquisto vale +5%:
    /// con numeri a tre cifre anche un singolo livello cambia l'intero mostrato (100 → 105 → 110…).
    public static let baseDamage = 100.0

    /// HP del primo strato e crescita per metro. Scalati come `baseDamage`: 10 colpi a strato.
    public static let hpBase = 1000.0
    public static let hpGrowth = 1.03

    /// Blocchi per strato (larghezza del pozzo scavato).
    public static let blocksPerLayer = 3

    /// Scala del valore delle gemme rispetto agli HP del blocco.
    public static let gemValueScale = 2.0

    /// Probabilità di gemma per blocco: 2% di base, fino a +18% con la Lanterna.
    public static let baseGemChance = 0.02
    public static let lanternMaxBonus = 0.18
    public static let lanternDecay = 0.93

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

    public static func offlineCap(elevatorLevel: Int) -> Double {
        (offlineBaseHours + offlineHoursPerElevator * Double(elevatorLevel)) * 3600
    }
}
