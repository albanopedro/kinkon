//
//  SpeedMonitor.swift
//  KinKon
//
//  Conversao m/s -> km/h e filtragem das leituras de GPS.
//
//  NAO importa CoreLocation de proposito: recebe valores puros. Isso permite
//  testar o filtro sem GPS e mantem o arquivo compilavel em qualquer toolchain.
//
//  Dialeto: Swift 4.0. Apenas Foundation.
//

import Foundation

/// Uma leitura crua vinda do GPS, ja reduzida aos campos que interessam.
/// Mapeia 1:1 para CLLocation:
///
///     speedMps            <- location.speed              (iOS 2.0+)
///     speedAccuracyMps    <- location.speedAccuracy      (iOS 10.0+)
///     horizontalAccuracyM <- location.horizontalAccuracy (iOS 2.0+)
///     timestamp           <- location.timestamp.timeIntervalSince1970
///
struct SpeedSample {
    /// Velocidade em metros por segundo. Negativo = invalido (o CoreLocation
    /// devolve -1 quando nao consegue determinar a velocidade).
    let speedMps: Double
    /// Precisao da velocidade em m/s. Negativo = desconhecida.
    let speedAccuracyMps: Double
    /// Precisao horizontal em metros. Negativo = fix invalido.
    let horizontalAccuracyM: Double
    /// Momento da leitura, em segundos.
    let timestamp: TimeInterval

    init(speedMps: Double,
         speedAccuracyMps: Double = -1.0,
         horizontalAccuracyM: Double = 10.0,
         timestamp: TimeInterval) {
        self.speedMps = speedMps
        self.speedAccuracyMps = speedAccuracyMps
        self.horizontalAccuracyM = horizontalAccuracyM
        self.timestamp = timestamp
    }
}

/// Motivo pelo qual uma leitura foi descartada. Util para a tela de status.
enum SpeedRejectionReason {
    case invalidSpeed
    case poorHorizontalAccuracy
    case poorSpeedAccuracy
    case implausibleJump
}

/// Filtro de velocidade.
///
/// Objetivo da spec: impedir que UMA leitura de GPS completamente errada
/// dispare o Kin-Kon, sem introduzir atraso grande e sem perder
/// responsividade perto dos 100 km/h.
///
/// Estrategia, em tres camadas baratas (custo O(1), sem buffers):
///
///  1. Validade dura  - descarta fix invalido, precisao ruim, valor absurdo.
///  2. Plausibilidade - descarta salto que exigiria aceleracao impossivel para
///                      um carro. Se DOIS saltos consecutivos concordarem, o
///                      GPS realmente mudou (tunel, perda de sinal) e o filtro
///                      se re-sincroniza em vez de travar.
///  3. Suavizacao     - media exponencial com alpha alto (0.6). Absorve ruido
///                      de +-1 km/h mantendo ~86% da resposta em 2 amostras
///                      (cerca de 2 s a 1 Hz).
///
/// O que este filtro NAO faz: impedir disparos repetidos na oscilacao
/// 99/100/99/100. Isso e responsabilidade da maquina de estados
/// (`KinKonController`), que so rearma abaixo de 95 km/h.
final class SpeedMonitor {

    /// Fator de conversao exigido pela spec: km/h = m/s x 3.6
    static let metersPerSecondToKmh: Double = 3.6

    // MARK: - Parametros do filtro

    /// Fixes com erro horizontal maior que isso sao ignorados.
    var maxHorizontalAccuracyM: Double = 50.0

    /// Se o GPS informar a precisao da velocidade e ela for pior que isso,
    /// a leitura e ignorada. Precisao desconhecida (negativa) e tolerada,
    /// porque o iPhone 6 nem sempre a fornece.
    var maxSpeedAccuracyMps: Double = 5.0

    /// Aceleracao/frenagem maxima considerada fisicamente possivel.
    /// 12 m/s^2 cobre com folga uma frenagem de emergencia; um Chevette
    /// acelerando faz algo em torno de 2 m/s^2.
    var maxAccelerationMps2: Double = 12.0

    /// Folga somada ao limite de aceleracao, para nao brigar com o ruido
    /// normal do GPS em amostras muito proximas no tempo.
    var accelerationToleranceMps: Double = 2.0

    /// Intervalo acima do qual o filtro considera que houve perda de sinal
    /// e re-sincroniza em vez de comparar com uma amostra velha.
    var gapResetSeconds: TimeInterval = 5.0

    /// Peso da amostra nova na media exponencial. 1.0 = sem suavizacao.
    var smoothingAlpha: Double = 0.6

    /// Numero de rejeicoes consecutivas por salto apos o qual o filtro aceita
    /// a nova realidade.
    var rejectionsBeforeResync: Int = 2

    /// Teto absoluto de sanidade.
    var absoluteMaxKmh: Double = 300.0

    // MARK: - Estado interno

    private var filteredKmh: Double?
    private var lastTimestamp: TimeInterval?
    private var consecutiveRejections: Int = 0

    /// Motivo da ultima leitura descartada, ou `nil` se a ultima foi aceita.
    private(set) var lastRejectionReason: SpeedRejectionReason?

    /// Ultimo valor filtrado entregue, em km/h.
    var currentSpeedKmh: Double? {
        return filteredKmh
    }

    // MARK: - Ciclo de vida

    init() {}

    /// Zera o filtro. Chamar ao (re)iniciar o monitoramento ou ao entrar/sair
    /// do modo de simulacao.
    func reset() {
        filteredKmh = nil
        lastTimestamp = nil
        consecutiveRejections = 0
        lastRejectionReason = nil
    }

    // MARK: - Processamento

    /// Processa uma leitura.
    ///
    /// - Returns: velocidade filtrada em km/h, ou `nil` se a leitura deve ser
    ///   ignorada (o chamador nao deve alimentar a maquina de estados nesse
    ///   caso, nem atualizar o mostrador).
    func process(_ sample: SpeedSample) -> Double? {
        // --- Camada 1: validade dura -------------------------------------
        if !sample.speedMps.isFinite || sample.speedMps < 0.0 {
            lastRejectionReason = .invalidSpeed
            return nil
        }
        if !sample.horizontalAccuracyM.isFinite
            || sample.horizontalAccuracyM < 0.0
            || sample.horizontalAccuracyM > maxHorizontalAccuracyM {
            lastRejectionReason = .poorHorizontalAccuracy
            return nil
        }
        if sample.speedAccuracyMps.isFinite
            && sample.speedAccuracyMps >= 0.0
            && sample.speedAccuracyMps > maxSpeedAccuracyMps {
            lastRejectionReason = .poorSpeedAccuracy
            return nil
        }

        let rawKmh = sample.speedMps * SpeedMonitor.metersPerSecondToKmh
        if rawKmh > absoluteMaxKmh {
            lastRejectionReason = .invalidSpeed
            return nil
        }

        // --- Primeira leitura ou retomada apos perda de sinal -------------
        guard let previousKmh = filteredKmh, let previousTs = lastTimestamp else {
            return accept(rawKmh, at: sample.timestamp)
        }

        let dt = sample.timestamp - previousTs
        if dt <= 0.0 || dt > gapResetSeconds {
            return accept(rawKmh, at: sample.timestamp)
        }

        // --- Camada 2: plausibilidade fisica -----------------------------
        let maxDeltaKmh =
            (maxAccelerationMps2 * dt + accelerationToleranceMps)
            * SpeedMonitor.metersPerSecondToKmh

        if abs(rawKmh - previousKmh) > maxDeltaKmh {
            consecutiveRejections += 1
            if consecutiveRejections < rejectionsBeforeResync {
                lastRejectionReason = .implausibleJump
                // O relogio avanca mesmo com a leitura descartada: este ERA um
                // fix valido, so nao acreditamos no valor. Sem isso, o `dt` da
                // proxima amostra cresceria, a janela de plausibilidade
                // afrouxaria e o caminho de re-sincronizacao abaixo nunca
                // seria alcancado.
                lastTimestamp = sample.timestamp
                return nil
            }
            // Duas leituras seguidas fora da faixa: nao foi um pico isolado.
            // Re-sincroniza no valor novo em vez de ficar preso no antigo.
            return accept(rawKmh, at: sample.timestamp)
        }

        // --- Camada 3: suavizacao ----------------------------------------
        consecutiveRejections = 0
        lastRejectionReason = nil
        let smoothed = smoothingAlpha * rawKmh + (1.0 - smoothingAlpha) * previousKmh
        filteredKmh = smoothed
        lastTimestamp = sample.timestamp
        return smoothed
    }

    /// Aceita um valor cru como novo ponto de partida do filtro.
    private func accept(_ kmh: Double, at timestamp: TimeInterval) -> Double {
        filteredKmh = kmh
        lastTimestamp = timestamp
        consecutiveRejections = 0
        lastRejectionReason = nil
        return kmh
    }
}
