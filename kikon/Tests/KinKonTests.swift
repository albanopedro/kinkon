//
//  KinKonTests.swift
//  KinKonTests
//
//  Cobre os cenarios exigidos pela secao 16 da spec, mais o filtro de GPS
//  e a persistencia das configuracoes.
//
//  O alvo de teste compila diretamente KinKonController.swift, SpeedMonitor.swift
//  e KinKonSettings.swift (sem @testable import, sem app host). Assim os testes
//  rodam como um bundle de logica pura, o que e o arranjo mais confiavel em
//  Xcode 9/10.
//
//  Dialeto: Swift 4.0.
//

import XCTest

class KinKonTests: XCTestCase {

    // MARK: - Helpers

    /// Roda uma sequencia de velocidades num controlador novo (100 / 5 por
    /// padrao) e devolve quantas vezes o Kin-Kon tocou.
    private func triggerCount(for speeds: [Double],
                              triggerSpeed: Double = 100.0,
                              hysteresis: Double = 5.0) -> Int {
        let controller = KinKonController(triggerSpeedKmh: triggerSpeed,
                                          hysteresisKmh: hysteresis)
        var fired = 0
        for speed in speeds {
            if controller.update(speedKmh: speed) {
                fired += 1
            }
        }
        XCTAssertEqual(fired, controller.triggerCount,
                       "O contador interno divergiu do retorno de update(speedKmh:)")
        return fired
    }

    // MARK: - Secao 16: cenarios obrigatorios

    func testDefaultsMatchSpec() {
        let controller = KinKonController()
        XCTAssertEqual(controller.triggerSpeedKmh, 100.0)
        XCTAssertEqual(controller.hysteresisKmh, 5.0)
        XCTAssertEqual(controller.resetSpeedKmh, 95.0)
        XCTAssertEqual(controller.state, .armed)
    }

    /// 99 -> 100 = 1 disparo
    func test_99_100_umDisparo() {
        XCTAssertEqual(triggerCount(for: [99, 100]), 1)
    }

    /// 100 -> 101 = 1 disparo
    func test_100_101_umDisparo() {
        XCTAssertEqual(triggerCount(for: [100, 101]), 1)
    }

    /// 100 -> 110 -> 120 = 1 disparo
    func test_100_110_120_umDisparo() {
        XCTAssertEqual(triggerCount(for: [100, 110, 120]), 1)
    }

    /// 100 -> 95 = 1 disparo (95 NAO rearma: a regra e speed < resetSpeed)
    func test_100_95_umDisparo() {
        XCTAssertEqual(triggerCount(for: [100, 95]), 1)
    }

    /// 100 -> 94 -> 100 = 2 disparos
    func test_100_94_100_doisDisparos() {
        XCTAssertEqual(triggerCount(for: [100, 94, 100]), 2)
    }

    /// 100 -> 120 -> 94 -> 100 = 2 disparos
    func test_100_120_94_100_doisDisparos() {
        XCTAssertEqual(triggerCount(for: [100, 120, 94, 100]), 2)
    }

    /// 100 -> 120 -> 99 -> 100 = 1 disparo (99 esta acima de 95, nao rearma)
    func test_100_120_99_100_umDisparo() {
        XCTAssertEqual(triggerCount(for: [100, 120, 99, 100]), 1)
    }

    /// Velocidade invalida = 0 disparos
    func testVelocidadesInvalidasNaoDisparam() {
        let invalidas: [Double] = [-1.0, -0.5, Double.nan, Double.infinity,
                                   -Double.infinity, 500.0, 9999.0]
        XCTAssertEqual(triggerCount(for: invalidas), 0)
    }

    // MARK: - Regra fundamental (secoes 5 e 30)

    /// 100 km/h e gatilho, nao teto: o monitoramento continua acima disso e
    /// nao ha disparo repetido em todo o ciclo de excesso.
    func testExcessoProlongadoDisparaUmaVezSo() {
        let subida: [Double] = [90, 95, 99, 100, 101, 105, 110, 120, 130, 140, 130, 120, 110, 100, 99, 96, 95]
        XCTAssertEqual(triggerCount(for: subida), 1)
    }

    /// Oscilacao em torno do gatilho nao pode gerar varios disparos.
    func testOscilacaoNoGatilhoNaoRepete() {
        let oscilacao: [Double] = [99, 100, 99, 100, 99, 100, 99, 100]
        XCTAssertEqual(triggerCount(for: oscilacao), 1)
    }

    /// Ciclo completo: dispara, rearma abaixo de 95, dispara de novo.
    func testCicloCompletoRearma() {
        let ciclo: [Double] = [100, 120, 110, 100, 99, 98, 96, 95, 94, 99, 100]
        XCTAssertEqual(triggerCount(for: ciclo), 2)
    }

    /// A sequencia do modo de teste (secao 15) deve dar exatamente 2 disparos.
    func testSequenciaDoModoDeTeste() {
        XCTAssertEqual(triggerCount(for: [99, 100, 110, 120, 94, 100]), 2)
    }

    // MARK: - Estado e histerese

    func testTransicoesDeEstado() {
        let controller = KinKonController()

        XCTAssertEqual(controller.state, .armed)
        XCTAssertFalse(controller.update(speedKmh: 99))
        XCTAssertEqual(controller.state, .armed)

        XCTAssertTrue(controller.update(speedKmh: 100))
        XCTAssertEqual(controller.state, .triggered)

        XCTAssertFalse(controller.update(speedKmh: 130))
        XCTAssertEqual(controller.state, .triggered)

        XCTAssertFalse(controller.update(speedKmh: 95))
        XCTAssertEqual(controller.state, .triggered, "95 nao deve rearmar")

        XCTAssertFalse(controller.update(speedKmh: 94.9))
        XCTAssertEqual(controller.state, .armed, "abaixo de 95 deve rearmar")
    }

    func testLeituraInvalidaPreservaEstado() {
        let controller = KinKonController()
        XCTAssertTrue(controller.update(speedKmh: 100))
        XCTAssertEqual(controller.state, .triggered)

        // Um valor invalido nao pode rearmar por engano.
        XCTAssertFalse(controller.update(speedKmh: -1))
        XCTAssertEqual(controller.state, .triggered)
        XCTAssertFalse(controller.update(speedKmh: Double.nan))
        XCTAssertEqual(controller.state, .triggered)

        XCTAssertFalse(controller.update(speedKmh: 94))
        XCTAssertEqual(controller.state, .armed)
    }

    func testHisteresePersonalizada() {
        // Gatilho 80, histerese 10 -> rearme em 70.
        XCTAssertEqual(triggerCount(for: [80, 75, 71, 80], triggerSpeed: 80, hysteresis: 10), 1)
        XCTAssertEqual(triggerCount(for: [80, 69, 80], triggerSpeed: 80, hysteresis: 10), 2)
    }

    func testHistereseNuncaZera() {
        // Histerese 0 tornaria resetSpeed == triggerSpeed e o sistema
        // rearmaria no mesmo instante em que dispara.
        let controller = KinKonController(triggerSpeedKmh: 100, hysteresisKmh: 0)
        XCTAssertGreaterThanOrEqual(controller.hysteresisKmh, KinKonController.minimumHysteresisKmh)
        XCTAssertLessThan(controller.resetSpeedKmh, controller.triggerSpeedKmh)
    }

    func testDesligadoNuncaDispara() {
        let controller = KinKonController()
        controller.enabled = false
        for speed in [99.0, 100.0, 120.0, 94.0, 100.0] {
            XCTAssertFalse(controller.update(speedKmh: speed))
        }
        XCTAssertEqual(controller.triggerCount, 0)
        XCTAssertEqual(controller.state, .armed)
    }

    // MARK: - Filtro de GPS (SpeedMonitor)

    /// 100 km/h = 27.7778 m/s
    private func mps(_ kmh: Double) -> Double {
        return kmh / SpeedMonitor.metersPerSecondToKmh
    }

    func testConversaoMetrosPorSegundo() {
        XCTAssertEqual(SpeedMonitor.metersPerSecondToKmh, 3.6)
        let monitor = SpeedMonitor()
        let value = monitor.process(SpeedSample(speedMps: mps(100), timestamp: 0))
        XCTAssertNotNil(value)
        XCTAssertEqual(value!, 100.0, accuracy: 0.001)
    }

    func testFixInvalidoEhDescartado() {
        let monitor = SpeedMonitor()
        // speed negativo: o CoreLocation usa -1 quando nao sabe a velocidade.
        XCTAssertNil(monitor.process(SpeedSample(speedMps: -1, timestamp: 0)))
        // precisao horizontal negativa: fix invalido.
        XCTAssertNil(monitor.process(SpeedSample(speedMps: mps(50), horizontalAccuracyM: -1, timestamp: 1)))
        // precisao horizontal ruim demais.
        XCTAssertNil(monitor.process(SpeedSample(speedMps: mps(50), horizontalAccuracyM: 200, timestamp: 2)))
        // precisao de velocidade ruim demais.
        XCTAssertNil(monitor.process(SpeedSample(speedMps: mps(50), speedAccuracyMps: 40, timestamp: 3)))
    }

    /// Um unico pico absurdo no meio de uma viagem estavel nao pode passar.
    func testPicoIsoladoEhRejeitado() {
        let monitor = SpeedMonitor()
        var t: TimeInterval = 0
        for _ in 0..<5 {
            _ = monitor.process(SpeedSample(speedMps: mps(90), timestamp: t))
            t += 1
        }
        // Salto de 90 para 250 km/h em 1 s: impossivel.
        XCTAssertNil(monitor.process(SpeedSample(speedMps: mps(250), timestamp: t)))
        t += 1
        // A leitura seguinte, coerente, volta a ser aceita.
        let recovered = monitor.process(SpeedSample(speedMps: mps(91), timestamp: t))
        XCTAssertNotNil(recovered)
        XCTAssertEqual(recovered!, 91.0, accuracy: 2.0)
    }

    /// Um pico isolado nao pode disparar o Kin-Kon (spec secao 9).
    func testPicoIsoladoNaoDisparaKinKon() {
        let monitor = SpeedMonitor()
        let controller = KinKonController()
        var t: TimeInterval = 0
        let leituras: [Double] = [80, 80, 81, 80, 250, 80, 81]
        for kmh in leituras {
            if let filtered = monitor.process(SpeedSample(speedMps: mps(kmh), timestamp: t)) {
                controller.update(speedKmh: filtered)
            }
            t += 1
        }
        XCTAssertEqual(controller.triggerCount, 0, "Um pico de GPS nao pode tocar o Kin-Kon")
    }

    /// Se o GPS realmente mudar (retomada apos tunel), o filtro re-sincroniza
    /// em vez de ficar preso no valor antigo.
    func testDoisSaltosConsecutivosResincronizam() {
        let monitor = SpeedMonitor()
        var t: TimeInterval = 0
        for _ in 0..<3 {
            _ = monitor.process(SpeedSample(speedMps: mps(40), timestamp: t))
            t += 1
        }
        XCTAssertNil(monitor.process(SpeedSample(speedMps: mps(110), timestamp: t)))
        t += 1
        let resynced = monitor.process(SpeedSample(speedMps: mps(110), timestamp: t))
        XCTAssertNotNil(resynced, "Duas leituras coerentes seguidas devem ser aceitas")
        XCTAssertEqual(resynced!, 110.0, accuracy: 1.0)
    }

    /// O filtro nao pode atrasar tanto a ponto de perder o gatilho: uma
    /// aceleracao real de 95 para 105 tem de cruzar os 100 rapidamente.
    func testFiltroContinuaResponsivoPertoDoGatilho() {
        let monitor = SpeedMonitor()
        let controller = KinKonController()
        var t: TimeInterval = 0

        _ = monitor.process(SpeedSample(speedMps: mps(95), timestamp: t))
        t += 1

        var amostrasAte100 = 0
        // Mantem 105 km/h reais; conta em quantas amostras o filtro chega a 100.
        for _ in 0..<6 {
            guard let filtered = monitor.process(SpeedSample(speedMps: mps(105), timestamp: t)) else {
                t += 1
                continue
            }
            amostrasAte100 += 1
            controller.update(speedKmh: filtered)
            if controller.triggerCount > 0 { break }
            t += 1
        }

        XCTAssertEqual(controller.triggerCount, 1)
        XCTAssertLessThanOrEqual(amostrasAte100, 3,
                                 "O filtro deve reagir em poucas amostras (cerca de 1 Hz no GPS)")
    }

    func testResetLimpaOFiltro() {
        let monitor = SpeedMonitor()
        _ = monitor.process(SpeedSample(speedMps: mps(90), timestamp: 0))
        XCTAssertNotNil(monitor.currentSpeedKmh)
        monitor.reset()
        XCTAssertNil(monitor.currentSpeedKmh)
        // Depois do reset, qualquer valor plausivel e aceito como novo inicio.
        let value = monitor.process(SpeedSample(speedMps: mps(120), timestamp: 100))
        XCTAssertNotNil(value)
        XCTAssertEqual(value!, 120.0, accuracy: 0.001)
    }

    // MARK: - Configuracoes

    func testPadroesDaSpec() {
        let settings = KinKonSettings()
        XCTAssertEqual(settings.triggerSpeedKmh, 100.0)
        XCTAssertEqual(settings.hysteresisKmh, 5.0)
        XCTAssertEqual(settings.volume, 1.0)
        XCTAssertTrue(settings.enabled)
        XCTAssertEqual(settings.resetSpeedKmh, 95.0)
    }

    func testClampDeValoresAbsurdos() {
        var settings = KinKonSettings(triggerSpeedKmh: 9999,
                                      hysteresisKmh: -50,
                                      volume: 7.5,
                                      enabled: true)
        settings.clamp()
        XCTAssertLessThanOrEqual(settings.triggerSpeedKmh, KinKonSettings.maxTriggerSpeedKmh)
        XCTAssertGreaterThanOrEqual(settings.hysteresisKmh, KinKonSettings.minHysteresisKmh)
        XCTAssertEqual(settings.volume, 1.0)
    }

    func testPersistenciaEmUserDefaults() {
        let suiteName = "KinKonTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Nao foi possivel criar um dominio de teste")
            return
        }

        let original = KinKonSettings(triggerSpeedKmh: 120,
                                      hysteresisKmh: 8,
                                      volume: 0.5,
                                      enabled: false)
        original.save(to: defaults)

        let loaded = KinKonSettings.load(from: defaults)
        XCTAssertEqual(loaded.triggerSpeedKmh, 120.0)
        XCTAssertEqual(loaded.hysteresisKmh, 8.0)
        XCTAssertEqual(loaded.volume, 0.5, accuracy: 0.0001)
        XCTAssertFalse(loaded.enabled)
        XCTAssertEqual(loaded.resetSpeedKmh, 112.0)

        defaults.removePersistentDomain(forName: suiteName)
    }

    func testDominioVazioCaiNosPadroes() {
        let suiteName = "KinKonTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Nao foi possivel criar um dominio de teste")
            return
        }
        let loaded = KinKonSettings.load(from: defaults)
        XCTAssertEqual(loaded.triggerSpeedKmh, 100.0)
        XCTAssertEqual(loaded.hysteresisKmh, 5.0)
        XCTAssertTrue(loaded.enabled)
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testControladorAplicaConfiguracoes() {
        let controller = KinKonController()
        let settings = KinKonSettings(triggerSpeedKmh: 80,
                                      hysteresisKmh: 10,
                                      volume: 1.0,
                                      enabled: true)
        controller.apply(settings: settings)
        XCTAssertEqual(controller.triggerSpeedKmh, 80.0)
        XCTAssertEqual(controller.resetSpeedKmh, 70.0)
        XCTAssertTrue(controller.update(speedKmh: 80))
    }
}
