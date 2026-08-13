//
//  SettingsViewController.swift
//  KinKon
//
//  Configuracoes persistidas em NSUserDefaults:
//
//      Velocidade de disparo  (padrao 100 km/h)
//      Histerese              (padrao 5 km/h)
//      Volume                 (padrao 100%)
//      Kin-Kon ativado        (padrao ligado)
//
//  UIKit puro. UIStepper / UISlider / UISwitch / UIStackView (iOS 9.0+).
//
//  Dialeto: Swift 4.0.
//

import UIKit

final class SettingsViewController: UIViewController {

    private let triggerStepper = UIStepper()
    private let hysteresisStepper = UIStepper()
    private let volumeSlider = UISlider()
    private let enabledSwitch = UISwitch()

    private let triggerValueLabel = UILabel()
    private let hysteresisValueLabel = UILabel()
    private let volumeValueLabel = UILabel()
    private let resetInfoLabel = UILabel()
    private let audioStatusLabel = UILabel()

    private var services: KinKonServices {
        return KinKonServices.shared
    }

    // MARK: - Ciclo de vida

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "CONFIGURACOES"
        view.backgroundColor = Theme.background
        buildInterface()
        loadCurrentValues()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    // MARK: - Interface

    private func buildInterface() {
        triggerStepper.minimumValue = KinKonSettings.minTriggerSpeedKmh
        triggerStepper.maximumValue = KinKonSettings.maxTriggerSpeedKmh
        triggerStepper.stepValue = 5.0
        triggerStepper.tintColor = Theme.accent
        triggerStepper.addTarget(self, action: #selector(didChangeTrigger), for: .valueChanged)

        hysteresisStepper.minimumValue = KinKonSettings.minHysteresisKmh
        hysteresisStepper.maximumValue = KinKonSettings.maxHysteresisKmh
        hysteresisStepper.stepValue = 1.0
        hysteresisStepper.tintColor = Theme.accent
        hysteresisStepper.addTarget(self, action: #selector(didChangeHysteresis), for: .valueChanged)

        volumeSlider.minimumValue = 0.0
        volumeSlider.maximumValue = 1.0
        volumeSlider.tintColor = Theme.accent
        volumeSlider.addTarget(self, action: #selector(didChangeVolume), for: .valueChanged)

        enabledSwitch.onTintColor = Theme.armed
        enabledSwitch.addTarget(self, action: #selector(didChangeEnabled), for: .valueChanged)

        resetInfoLabel.font = UIFont.systemFont(ofSize: 14.0)
        resetInfoLabel.textColor = Theme.secondaryText
        resetInfoLabel.numberOfLines = 0

        audioStatusLabel.font = UIFont.systemFont(ofSize: 13.0)
        audioStatusLabel.textColor = Theme.secondaryText
        audioStatusLabel.numberOfLines = 0

        let testButton = UIButton(type: .system)
        testButton.setTitle("TESTAR KIN-KON", for: .normal)
        testButton.setTitleColor(Theme.primaryText, for: .normal)
        testButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17.0)
        testButton.backgroundColor = Theme.accent
        testButton.layer.cornerRadius = 8.0
        testButton.heightAnchor.constraint(equalToConstant: 50.0).isActive = true
        testButton.addTarget(self, action: #selector(didTapTest), for: .touchUpInside)

        let restoreButton = UIButton(type: .system)
        restoreButton.setTitle("RESTAURAR PADROES", for: .normal)
        restoreButton.setTitleColor(Theme.secondaryText, for: .normal)
        restoreButton.titleLabel?.font = UIFont.systemFont(ofSize: 15.0)
        restoreButton.addTarget(self, action: #selector(didTapRestore), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [
            makeRow(title: "Velocidade de disparo", value: triggerValueLabel, control: triggerStepper),
            makeRow(title: "Histerese", value: hysteresisValueLabel, control: hysteresisStepper),
            resetInfoLabel,
            makeRow(title: "Volume", value: volumeValueLabel, control: nil),
            volumeSlider,
            makeRow(title: "Kin-Kon ativado", value: nil, control: enabledSwitch),
            testButton,
            audioStatusLabel,
            restoreButton
        ])
        stack.axis = .vertical
        stack.spacing = 18.0
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 24.0),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20.0),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20.0)
        ])
    }

    /// Uma linha: titulo a esquerda, valor e controle a direita.
    private func makeRow(title: String, value: UILabel?, control: UIView?) -> UIView {
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = UIFont.systemFont(ofSize: 17.0)
        titleLabel.textColor = Theme.primaryText

        var arranged: [UIView] = [titleLabel]
        if let value = value {
            value.font = Theme.speedFont(size: 17.0)
            value.textColor = Theme.primaryText
            value.textAlignment = .right
            arranged.append(value)
        }
        if let control = control {
            arranged.append(control)
        }

        let row = UIStackView(arrangedSubviews: arranged)
        row.axis = .horizontal
        row.spacing = 12.0
        row.alignment = .center
        // O titulo cede espaco antes do valor e do controle.
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return row
    }

    // MARK: - Carga e gravacao

    private func loadCurrentValues() {
        let settings = services.settings
        triggerStepper.value = settings.triggerSpeedKmh
        hysteresisStepper.value = settings.hysteresisKmh
        volumeSlider.value = settings.volume
        enabledSwitch.isOn = settings.enabled
        refreshLabels()
    }

    private func refreshLabels() {
        let settings = services.settings
        triggerValueLabel.text = "\(Int(settings.triggerSpeedKmh.rounded())) km/h"
        hysteresisValueLabel.text = "\(Int(settings.hysteresisKmh.rounded())) km/h"
        volumeValueLabel.text = "\(Int((settings.volume * 100.0).rounded()))%"
        resetInfoLabel.text = "O Kin-Kon toca uma vez ao atingir \(Int(settings.triggerSpeedKmh.rounded())) km/h e so rearma abaixo de \(Int(settings.resetSpeedKmh.rounded())) km/h."

        if services.audio.isReady {
            audioStatusLabel.text = "Audio: kin-kon.wav carregado."
        } else {
            audioStatusLabel.text = "Audio: " + (services.audio.lastErrorDescription ?? "indisponivel.")
        }
    }

    private func mutate(_ change: (inout KinKonSettings) -> Void) {
        var settings = services.settings
        change(&settings)
        settings.clamp()
        services.settings = settings
        refreshLabels()
    }

    // MARK: - Acoes

    @objc private func didChangeTrigger() {
        let newValue = triggerStepper.value
        mutate { $0.triggerSpeedKmh = newValue }
    }

    @objc private func didChangeHysteresis() {
        let newValue = hysteresisStepper.value
        mutate { $0.hysteresisKmh = newValue }
    }

    @objc private func didChangeVolume() {
        let newValue = volumeSlider.value
        mutate { $0.volume = newValue }
    }

    @objc private func didChangeEnabled() {
        let newValue = enabledSwitch.isOn
        mutate { $0.enabled = newValue }
    }

    @objc private func didTapTest() {
        services.audio.playKinKon()
        refreshLabels()
    }

    @objc private func didTapRestore() {
        KinKonSettings.resetToDefaults()
        services.settings = KinKonSettings()
        loadCurrentValues()
    }
}
