//
//  SimulationViewController.swift
//  KinKon
//
//  Modo de teste (spec secao 15).
//
//  Permite injetar velocidades na maquina de estados sem carro e sem GPS.
//  Enquanto esta tela esta visivel, as leituras reais do GPS sao ignoradas
//  (KinKonServices.isSimulating).
//
//  A sequencia pronta 99, 100, 110, 120, 94, 100 deve produzir exatamente
//  DOIS disparos.
//
//  Dialeto: Swift 4.0.
//

import UIKit

final class SimulationViewController: UIViewController {

    /// Velocidades exigidas pela spec.
    private static let presets: [Double] = [0, 50, 94, 95, 99, 100, 101, 110, 120]

    /// Sequencia de exemplo da spec. Resultado esperado: 2 disparos.
    private static let scriptedSequence: [Double] = [99, 100, 110, 120, 94, 100]

    private let stateLabel = UILabel()
    private let logView = UITextView()
    private let runButton = UIButton(type: .system)

    private var sequenceTimer: Timer?
    private var sequenceIndex = 0

    private var services: KinKonServices {
        return KinKonServices.shared
    }

    // MARK: - Ciclo de vida

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "MODO DE TESTE"
        view.backgroundColor = Theme.background
        buildInterface()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        services.isSimulating = true
        services.controller.reset()
        appendLog("--- simulacao iniciada (estado: ARMADO) ---")
        refreshState()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSequence()
        services.isSimulating = false
        // Volta ao mundo real com a maquina de estados limpa.
        services.controller.reset()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        return .lightContent
    }

    // MARK: - Interface

    private func buildInterface() {
        stateLabel.font = UIFont.boldSystemFont(ofSize: 20.0)
        stateLabel.textAlignment = .center

        logView.backgroundColor = Theme.panel
        logView.textColor = Theme.primaryText
        logView.font = Theme.speedFont(size: 13.0)
        logView.isEditable = false
        logView.layer.cornerRadius = 8.0

        runButton.setTitle("RODAR SEQUENCIA  99·100·110·120·94·100", for: .normal)
        runButton.setTitleColor(Theme.primaryText, for: .normal)
        runButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 14.0)
        runButton.titleLabel?.numberOfLines = 2
        runButton.titleLabel?.textAlignment = .center
        runButton.backgroundColor = Theme.accent
        runButton.layer.cornerRadius = 8.0
        runButton.addTarget(self, action: #selector(didTapRunSequence), for: .touchUpInside)

        let clearButton = UIButton(type: .system)
        clearButton.setTitle("LIMPAR E REARMAR", for: .normal)
        clearButton.setTitleColor(Theme.secondaryText, for: .normal)
        clearButton.titleLabel?.font = UIFont.systemFont(ofSize: 15.0)
        clearButton.addTarget(self, action: #selector(didTapClear), for: .touchUpInside)

        // Grade de botoes com as velocidades da spec, 3 por linha.
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 10.0
        grid.distribution = .fillEqually

        var row: UIStackView? = nil
        for (index, speed) in SimulationViewController.presets.enumerated() {
            if index % 3 == 0 {
                let newRow = UIStackView()
                newRow.axis = .horizontal
                newRow.spacing = 10.0
                newRow.distribution = .fillEqually
                grid.addArrangedSubview(newRow)
                row = newRow
            }
            row?.addArrangedSubview(makePresetButton(speed: speed))
        }

        let stack = UIStackView(arrangedSubviews: [stateLabel, grid, runButton, logView, clearButton])
        stack.axis = .vertical
        stack.spacing = 14.0
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.topAnchor, constant: 16.0),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16.0),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16.0),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16.0),
            grid.heightAnchor.constraint(equalToConstant: 160.0),
            runButton.heightAnchor.constraint(equalToConstant: 54.0)
        ])
    }

    private func makePresetButton(speed: Double) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle("\(Int(speed))", for: .normal)
        button.setTitleColor(Theme.primaryText, for: .normal)
        button.titleLabel?.font = Theme.speedFont(size: 22.0)
        button.backgroundColor = Theme.panel
        button.layer.cornerRadius = 8.0
        // O tag carrega a velocidade, evitando um dicionario auxiliar.
        button.tag = Int(speed)
        button.addTarget(self, action: #selector(didTapPreset(_:)), for: .touchUpInside)
        return button
    }

    // MARK: - Injecao de velocidade

    /// Alimenta a maquina de estados diretamente, sem passar pelo filtro de
    /// GPS: o objetivo do modo de teste e exercitar a regra de disparo.
    private func inject(speed: Double) {
        let fired = services.handleSpeed(speed)
        let marker = fired ? "  ->  KIN-KON" : ""
        appendLog(String(format: "%6.0f km/h   %@%@",
                         speed,
                         services.controller.state == .armed ? "ARMADO   " : "DISPARADO",
                         marker))
        refreshState()
    }

    private func refreshState() {
        let count = services.controller.triggerCount
        switch services.controller.state {
        case .armed:
            stateLabel.text = "●  ARMADO   ·   disparos: \(count)"
            stateLabel.textColor = Theme.armed
        case .triggered:
            stateLabel.text = "●  DISPARADO   ·   disparos: \(count)"
            stateLabel.textColor = Theme.triggered
        }
    }

    private func appendLog(_ line: String) {
        let updated = (logView.text ?? "") + line + "\n"
        logView.text = updated
        // Mantem a ultima linha visivel.
        let length = (updated as NSString).length
        if length > 0 {
            logView.scrollRangeToVisible(NSRange(location: length - 1, length: 1))
        }
    }

    // MARK: - Acoes

    @objc private func didTapPreset(_ sender: UIButton) {
        inject(speed: Double(sender.tag))
    }

    @objc private func didTapClear() {
        stopSequence()
        services.controller.reset()
        logView.text = ""
        appendLog("--- rearmado ---")
        refreshState()
    }

    @objc private func didTapRunSequence() {
        stopSequence()
        services.controller.reset()
        logView.text = ""
        appendLog("--- sequencia: esperado 2 disparos ---")
        sequenceIndex = 0
        refreshState()
        // 1 s por passo, para dar tempo de ouvir cada Kin-Kon.
        sequenceTimer = Timer.scheduledTimer(timeInterval: 1.0,
                                             target: self,
                                             selector: #selector(stepSequence),
                                             userInfo: nil,
                                             repeats: true)
    }

    @objc private func stepSequence() {
        let sequence = SimulationViewController.scriptedSequence
        if sequenceIndex >= sequence.count {
            stopSequence()
            appendLog("--- fim: \(services.controller.triggerCount) disparo(s) ---")
            return
        }
        inject(speed: sequence[sequenceIndex])
        sequenceIndex += 1
    }

    private func stopSequence() {
        sequenceTimer?.invalidate()
        sequenceTimer = nil
    }
}
