//
//  KinKonSettings.swift
//  KinKon
//
//  Persistencia das configuracoes via NSUserDefaults.
//  (Em Swift 3+ a classe NSUserDefaults e importada com o nome `UserDefaults`;
//   e exatamente a mesma classe do Objective-C, disponivel desde o iOS 2.0.)
//
//  Dialeto: Swift 4.0. Apenas Foundation.
//

import Foundation

/// Configuracoes do usuario, com valores padrao definidos pela spec:
///
///     Velocidade de disparo : 100 km/h
///     Histerese             : 5 km/h
///     Volume                : 100%
///     Kin-Kon               : Ativado
///
struct KinKonSettings {

    // MARK: - Chaves do NSUserDefaults

    struct Keys {
        static let triggerSpeed = "KinKon.triggerSpeedKmh"
        static let hysteresis   = "KinKon.hysteresisKmh"
        static let volume       = "KinKon.volume"
        static let enabled      = "KinKon.enabled"
    }

    // MARK: - Padroes

    static let defaultTriggerSpeedKmh: Double = 100.0
    static let defaultHysteresisKmh: Double   = 5.0
    static let defaultVolume: Float           = 1.0
    static let defaultEnabled: Bool           = true

    // MARK: - Faixas aceitas pela tela de configuracoes

    static let minTriggerSpeedKmh: Double = 20.0
    static let maxTriggerSpeedKmh: Double = 200.0
    static let minHysteresisKmh: Double   = 1.0
    static let maxHysteresisKmh: Double   = 30.0

    // MARK: - Valores

    var triggerSpeedKmh: Double
    var hysteresisKmh: Double
    var volume: Float
    var enabled: Bool

    /// Velocidade abaixo da qual o sistema rearma.
    var resetSpeedKmh: Double {
        return triggerSpeedKmh - hysteresisKmh
    }

    // MARK: - Inicializacao

    init(triggerSpeedKmh: Double = KinKonSettings.defaultTriggerSpeedKmh,
         hysteresisKmh: Double = KinKonSettings.defaultHysteresisKmh,
         volume: Float = KinKonSettings.defaultVolume,
         enabled: Bool = KinKonSettings.defaultEnabled) {
        self.triggerSpeedKmh = triggerSpeedKmh
        self.hysteresisKmh = hysteresisKmh
        self.volume = volume
        self.enabled = enabled
        clamp()
    }

    /// Mantem os valores dentro de faixas utilizaveis, para que nenhuma
    /// configuracao invalida quebre a maquina de estados.
    mutating func clamp() {
        if !triggerSpeedKmh.isFinite {
            triggerSpeedKmh = KinKonSettings.defaultTriggerSpeedKmh
        }
        if !hysteresisKmh.isFinite {
            hysteresisKmh = KinKonSettings.defaultHysteresisKmh
        }
        triggerSpeedKmh = min(max(triggerSpeedKmh, KinKonSettings.minTriggerSpeedKmh),
                              KinKonSettings.maxTriggerSpeedKmh)
        hysteresisKmh = min(max(hysteresisKmh, KinKonSettings.minHysteresisKmh),
                            KinKonSettings.maxHysteresisKmh)
        if !(volume >= 0.0) { volume = 0.0 }
        if volume > 1.0 { volume = 1.0 }
    }

    // MARK: - Persistencia

    /// Le as configuracoes. Chaves ausentes caem no valor padrao.
    static func load(from defaults: UserDefaults = UserDefaults.standard) -> KinKonSettings {
        var settings = KinKonSettings()

        if defaults.object(forKey: Keys.triggerSpeed) != nil {
            settings.triggerSpeedKmh = defaults.double(forKey: Keys.triggerSpeed)
        }
        if defaults.object(forKey: Keys.hysteresis) != nil {
            settings.hysteresisKmh = defaults.double(forKey: Keys.hysteresis)
        }
        if defaults.object(forKey: Keys.volume) != nil {
            settings.volume = defaults.float(forKey: Keys.volume)
        }
        if defaults.object(forKey: Keys.enabled) != nil {
            settings.enabled = defaults.bool(forKey: Keys.enabled)
        }

        settings.clamp()
        return settings
    }

    /// Grava as configuracoes.
    func save(to defaults: UserDefaults = UserDefaults.standard) {
        var copy = self
        copy.clamp()
        defaults.set(copy.triggerSpeedKmh, forKey: Keys.triggerSpeed)
        defaults.set(copy.hysteresisKmh, forKey: Keys.hysteresis)
        defaults.set(copy.volume, forKey: Keys.volume)
        defaults.set(copy.enabled, forKey: Keys.enabled)
        defaults.synchronize()
    }

    /// Restaura os padroes de fabrica.
    static func resetToDefaults(in defaults: UserDefaults = UserDefaults.standard) {
        defaults.removeObject(forKey: Keys.triggerSpeed)
        defaults.removeObject(forKey: Keys.hysteresis)
        defaults.removeObject(forKey: Keys.volume)
        defaults.removeObject(forKey: Keys.enabled)
        defaults.synchronize()
    }
}
