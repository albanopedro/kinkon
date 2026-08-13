//
//  KinKonController.swift
//  KinKon
//
//  Maquina de estados do Kin-Kon.
//
//  Este arquivo usa APENAS Foundation. Sem UIKit, sem CoreLocation.
//  Isso o torna testavel de forma isolada e mantem a regra de disparo
//  independente de qualquer detalhe de plataforma.
//
//  Dialeto: Swift 4.0 (compila tambem em Swift 3.2 / 4.2 / 5.x).
//

import Foundation

/// Estado do sistema de alerta.
///
/// - armed:     pronto para disparar quando a velocidade atingir o gatilho.
/// - triggered: ja disparou neste ciclo de excesso; nao dispara de novo
///              ate a velocidade cair abaixo de `resetSpeedKmh`.
enum KinKonState {
    case armed
    case triggered
}

/// Implementa a regra fundamental do projeto:
///
///     if state == .armed && speed >= triggerSpeed {
///         playKinKon()
///         state = .triggered
///     }
///     if state == .triggered && speed < resetSpeed {
///         state = .armed
///     }
///
/// 100 km/h NAO e velocidade maxima: e o ponto de disparo. O monitoramento
/// continua normalmente a 101, 110, 120, 130 km/h. O audio toca uma unica vez
/// por ciclo de excesso, e um novo ciclo so comeca depois de cair abaixo de
/// `resetSpeedKmh` (por padrao 95 km/h).
final class KinKonController {

    // MARK: - Limites de sanidade

    /// Acima disso a leitura e considerada absurda para um Chevette
    /// (ou para qualquer carro de rua) e simplesmente ignorada.
    static let maxPlausibleSpeedKmh: Double = 300.0

    /// Histerese minima aceita. Impede resetSpeed >= triggerSpeed,
    /// o que faria o sistema rearmar no mesmo instante em que dispara.
    static let minimumHysteresisKmh: Double = 1.0

    // MARK: - Configuracao

    private var triggerSpeedValue: Double = 100.0
    private var hysteresisValue: Double = 5.0

    /// Velocidade de disparo, em km/h. Padrao 100.
    var triggerSpeedKmh: Double {
        get { return triggerSpeedValue }
        set { triggerSpeedValue = newValue }
    }

    /// Histerese, em km/h. Padrao 5. Nunca menor que `minimumHysteresisKmh`.
    var hysteresisKmh: Double {
        get { return hysteresisValue }
        set {
            let sanitized = newValue.isFinite ? newValue : KinKonController.minimumHysteresisKmh
            hysteresisValue = max(KinKonController.minimumHysteresisKmh, sanitized)
        }
    }

    /// Kin-Kon ligado/desligado. Quando desligado o sistema fica permanentemente
    /// ARMADO e nunca dispara; ao religar, ele volta a valer a partir do
    /// estado atual da velocidade.
    var enabled: Bool = true

    /// Velocidade de rearme, em km/h. Padrao 95 (= 100 - 5).
    var resetSpeedKmh: Double {
        return triggerSpeedValue - hysteresisValue
    }

    // MARK: - Estado

    private(set) var state: KinKonState = .armed

    /// Quantidade total de disparos desde o ultimo `reset()`.
    /// Usado pelos testes e pelo modo de simulacao.
    private(set) var triggerCount: Int = 0

    /// Ultima velocidade valida processada, em km/h. `nil` antes da primeira
    /// leitura valida.
    private(set) var lastValidSpeedKmh: Double?

    // MARK: - Ciclo de vida

    init() {}

    convenience init(triggerSpeedKmh: Double, hysteresisKmh: Double) {
        self.init()
        self.triggerSpeedKmh = triggerSpeedKmh
        self.hysteresisKmh = hysteresisKmh
    }

    /// Aplica as configuracoes persistidas.
    func apply(settings: KinKonSettings) {
        triggerSpeedKmh = settings.triggerSpeedKmh
        hysteresisKmh = settings.hysteresisKmh
        enabled = settings.enabled
    }

    /// Volta ao estado inicial (ARMADO, zero disparos).
    func reset() {
        state = .armed
        triggerCount = 0
        lastValidSpeedKmh = nil
    }

    // MARK: - Regra principal

    /// Processa uma leitura de velocidade.
    ///
    /// - Parameter speedKmh: velocidade em km/h. Valores invalidos
    ///   (NaN, infinito, negativo, ou acima de `maxPlausibleSpeedKmh`)
    ///   sao ignorados: nao mudam o estado e nao disparam.
    /// - Returns: `true` apenas na transicao ARMADO -> DISPARADO, ou seja,
    ///   exatamente no instante em que o audio deve tocar.
    @discardableResult
    func update(speedKmh: Double) -> Bool {
        guard isValid(speedKmh: speedKmh) else {
            // Leitura invalida: preserva o estado anterior por completo.
            return false
        }

        lastValidSpeedKmh = speedKmh

        guard enabled else {
            // Desligado: nunca dispara e permanece armado, de modo que ao
            // religar o comportamento seja previsivel.
            state = .armed
            return false
        }

        switch state {
        case .armed:
            if speedKmh >= triggerSpeedValue {
                state = .triggered
                triggerCount += 1
                return true
            }
        case .triggered:
            if speedKmh < resetSpeedKmh {
                state = .armed
            }
        }

        return false
    }

    /// Uma leitura so e considerada utilizavel se for um numero finito,
    /// nao negativo e dentro de uma faixa plausivel.
    func isValid(speedKmh: Double) -> Bool {
        if !speedKmh.isFinite { return false }
        if speedKmh < 0.0 { return false }
        if speedKmh > KinKonController.maxPlausibleSpeedKmh { return false }
        return true
    }
}
