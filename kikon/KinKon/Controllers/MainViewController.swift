//
//  MainViewController.swift
//  KinKon
//
//  Tela principal:
//
//          KIN-KON
//
//          98 km/h
//
//         ● ARMADO
//
//       Limite: 100 km/h
//
//  UIKit puro, layout em codigo com NSLayoutAnchor (iOS 9.0+).
//  Sem SwiftUI, sem storyboard, sem animacoes.
//
//  Dialeto: Swift 4.0.
//

import UIKit

final class MainViewController: UIViewController, LocationServiceDelegate {

    // MARK: - Views

    private let speedLabel = UILabel()
    private let unitLabel = UILabel()
    private let stateLabel = UILabel()
    private let gpsLabel = UILabel()
    private let limitLabel = UILabel()
    private let testButton = UIButton(type: .system)
    private let settingsButton = UIButton(type: .system)
    private let simulationButton = UIButton(type: .system)

    // MARK: - Estado de exibicao

    /// Ultimo valor inteiro desenhado. Evita redesenhar o texto a cada leitura
    /// quando o numero nao mudou (spec: baixo uso de CPU).
    private var displayedSpeed: Int = -1
    private var statusTimer: Timer?

    private var services: KinKonServices {
        return KinKonServices.shared
    }

    // MARK: - Ciclo de vida

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "KIN-KON"
        view.backgroundColor = Theme.background
        buildInterface()
        refreshLimitLabel()
        refreshStateLabel()
        renderSpeed(nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        services.isSimulating = false
        services.location.delegate = self
        gpsLabel.text = services.location.status.displayText
        refreshLimitLabel()
        refreshStateLabel()
        startStatusTimer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopStatusTimer()
    }

    // Barra de status clara sobre fundo escuro.
    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    // MARK: - Construcao da interface

    private func buildInterface() {
        speedLabel.font = Theme.speedFont(size: 96.0)
        speedLabel.textColor = Theme.primaryText
        speedLabel.textAlignment = .center
        speedLabel.adjustsFontSizeToFitWidth = true
        speedLabel.minimumScaleFactor = 0.5

        unitLabel.font = UIFont.systemFont(ofSize: 20.0)
        unitLabel.textColor = Theme.secondaryText
        unitLabel.textAlignment = .center
        unitLabel.text = "km/h"

        stateLabel.font = UIFont.boldSystemFont(ofSize: 24.0)
        stateLabel.textAlignment = .center

        gpsLabel.font = UIFont.systemFont(ofSize: 14.0)
        gpsLabel.textColor = Theme.secondaryText
        gpsLabel.textAlignment = .center

        limitLabel.font = UIFont.systemFont(ofSize: 16.0)
        limitLabel.textColor = Theme.secondaryText
        limitLabel.textAlignment = .center

        style(button: testButton, title: "TESTAR KIN-KON", background: Theme.accent)
        testButton.addTarget(self, action: #selector(didTapTest), for: .touchUpInside)

        style(button: settingsButton, title: "CONFIGURACOES", background: Theme.panel)
        settingsButton.addTarget(self, action: #selector(didTapSettings), for: .touchUpInside)

        style(button: simulationButton, title: "MODO DE TESTE", background: Theme.panel)
        simulationButton.addTarget(self, action: #selector(didTapSimulation), for: .touchUpInside)

        let views: [UIView] = [speedLabel, unitLabel, stateLabel, gpsLabel,
                               limitLabel, testButton, settingsButton, simulationButton]
        for subview in views {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }

        let margin: CGFloat = 24.0

        NSLayoutConstraint.activate([
            speedLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: 28.0),
            speedLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: margin),
            speedLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -margin),

            unitLabel.topAnchor.constraint(equalTo: speedLabel.bottomAnchor, constant: 0.0),
            unitLabel.leadingAnchor.constraint(equalTo: speedLabel.leadingAnchor),
            unitLabel.trailingAnchor.constraint(equalTo: speedLabel.trailingAnchor),

            stateLabel.topAnchor.constraint(equalTo: unitLabel.bottomAnchor, constant: 24.0),
            stateLabel.leadingAnchor.constraint(equalTo: speedLabel.leadingAnchor),
            stateLabel.trailingAnchor.constraint(equalTo: speedLabel.trailingAnchor),

            limitLabel.topAnchor.constraint(equalTo: stateLabel.bottomAnchor, constant: 12.0),
            limitLabel.leadingAnchor.constraint(equalTo: speedLabel.leadingAnchor),
            limitLabel.trailingAnchor.constraint(equalTo: speedLabel.trailingAnchor),

            gpsLabel.topAnchor.constraint(equalTo: limitLabel.bottomAnchor, constant: 6.0),
            gpsLabel.leadingAnchor.constraint(equalTo: speedLabel.leadingAnchor),
            gpsLabel.trailingAnchor.constraint(equalTo: speedLabel.trailingAnchor),

            testButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: margin),
            testButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -margin),
            testButton.heightAnchor.constraint(equalToConstant: 54.0),
            testButton.bottomAnchor.constraint(equalTo: settingsButton.topAnchor, constant: -12.0),

            settingsButton.leadingAnchor.constraint(equalTo: testButton.leadingAnchor),
            settingsButton.trailingAnchor.constraint(equalTo: testButton.trailingAnchor),
            settingsButton.heightAnchor.constraint(equalToConstant: 48.0),
            settingsButton.bottomAnchor.constraint(equalTo: simulationButton.topAnchor, constant: -12.0),

            simulationButton.leadingAnchor.constraint(equalTo: testButton.leadingAnchor),
            simulationButton.trailingAnchor.constraint(equalTo: testButton.trailingAnchor),
            simulationButton.heightAnchor.constraint(equalToConstant: 48.0),
            simulationButton.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -24.0)
        ])
    }

    private func style(button: UIButton, title: String, background: UIColor) {
        button.setTitle(title, for: .normal)
        button.setTitleColor(Theme.primaryText, for: .normal)
        button.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17.0)
        button.backgroundColor = background
        button.layer.cornerRadius = 8.0
    }

    // MARK: - Atualizacao da tela

    private func renderSpeed(_ speedKmh: Double?) {
        guard let speedKmh = speedKmh else {
            speedLabel.text = "--"
            displayedSpeed = -1
            return
        }
        let rounded = Int(speedKmh.rounded())
        if rounded != displayedSpeed {
            displayedSpeed = rounded
            speedLabel.text = "\(rounded)"
        }
    }

    private func refreshLimitLabel() {
        let trigger = Int(services.settings.triggerSpeedKmh.rounded())
        let reset = Int(services.settings.resetSpeedKmh.rounded())
        limitLabel.text = "Limite: \(trigger) km/h   ·   Rearme: \(reset) km/h"
    }

    private func refreshStateLabel() {
        if !services.settings.enabled {
            stateLabel.text = "●  DESLIGADO"
            stateLabel.textColor = Theme.disabled
            return
        }
        switch services.controller.state {
        case .armed:
            stateLabel.text = "●  ARMADO"
            stateLabel.textColor = Theme.armed
        case .triggered:
            stateLabel.text = "●  DISPARADO"
            stateLabel.textColor = Theme.triggered
        }
    }

    // MARK: - Timer de status

    private func startStatusTimer() {
        stopStatusTimer()
        // 1 Hz: suficiente para detectar perda de sinal, custo de CPU irrisorio.
        statusTimer = Timer.scheduledTimer(timeInterval: 1.0,
                                           target: self,
                                           selector: #selector(tickStatus),
                                           userInfo: nil,
                                           repeats: true)
    }

    private func stopStatusTimer() {
        statusTimer?.invalidate()
        statusTimer = nil
    }

    @objc private func tickStatus() {
        services.location.refreshStatus()
        gpsLabel.text = services.location.status.displayText
        refreshStateLabel()
    }

    // MARK: - Acoes

    @objc private func didTapTest() {
        services.audio.playKinKon()
        if !services.audio.isReady {
            let message = services.audio.lastErrorDescription ?? "Audio indisponivel."
            let alert = UIAlertController(title: "Audio", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
            present(alert, animated: true, completion: nil)
        }
    }

    @objc private func didTapSettings() {
        navigationController?.pushViewController(SettingsViewController(), animated: true)
    }

    @objc private func didTapSimulation() {
        navigationController?.pushViewController(SimulationViewController(), animated: true)
    }

    // MARK: - LocationServiceDelegate

    func locationService(_ service: LocationService, didUpdateSpeedKmh speedKmh: Double) {
        // Em modo de simulacao o GPS real e ignorado.
        if services.isSimulating { return }
        renderSpeed(speedKmh)
        services.handleSpeed(speedKmh)
        refreshStateLabel()
    }

    func locationService(_ service: LocationService, didChangeStatus status: GPSStatus) {
        gpsLabel.text = status.displayText
        if status != .active {
            renderSpeed(nil)
        }
    }
}
