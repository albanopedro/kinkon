//
//  AudioService.swift
//  KinKon
//
//  Reproducao do som do Kin-Kon com AVFoundation / AVAudioPlayer.
//
//  Compatibilidade de API
//  ----------------------
//  As chamadas de AVAudioSession usadas aqui existem desde o iOS 10.0
//  (`setCategory(_:with:)` e `setActive(_:with:)`), portanto valem no
//  iOS 10.3.3. O que muda entre toolchains e apenas o NOME em Swift:
//
//      Swift  < 4.2 (Xcode 9.x / 10.x)  -> AVAudioSessionCategoryPlayback (String)
//                                          setCategory(_:with:)
//                                          setActive(_:with:)
//      Swift >= 4.2 (Xcode 10.x / 11+)  -> AVAudioSession.Category.playback
//                                          setCategory(_:options:)
//                                          setActive(_:options:)
//
//  Os blocos `#if swift(>=4.2)` abaixo mantem UM UNICO arquivo compilavel nos
//  dois mundos. `#if swift(...)` existe desde o Swift 2.2, entao nao quebra o
//  toolchain antigo.
//
//  Dialeto: Swift 4.0.
//

import Foundation
import AVFoundation

final class AudioService: NSObject, AVAudioPlayerDelegate {

    /// Nome do arquivo em Resources/. O usuario pode substituir o placeholder
    /// pelo audio real mantendo o mesmo nome.
    static let soundFileName = "kin-kon"
    static let soundFileExtension = "wav"

    /// `true` se o arquivo de audio foi carregado com sucesso.
    private(set) var isReady = false

    /// Descricao do ultimo erro, para exibir na tela de configuracoes.
    private(set) var lastErrorDescription: String?

    /// Volume de 0.0 a 1.0.
    var volume: Float = 1.0 {
        didSet {
            if volume < 0.0 { volume = 0.0 }
            if volume > 1.0 { volume = 1.0 }
            player?.volume = volume
        }
    }

    private var player: AVAudioPlayer?

    // MARK: - Ciclo de vida

    override init() {
        super.init()
        configureSession()
        loadSound()
    }

    // MARK: - Sessao de audio

    /// Categoria `.playback`:
    ///  - toca pelo ALTO-FALANTE do iPhone (nao pelo receiver);
    ///  - continua tocando com a chave de silencioso LIGADA, essencial para um
    ///    modulo instalado no carro;
    ///  - permite audio com o app em segundo plano.
    ///
    /// `.duckOthers` abaixa temporariamente o volume de outro audio (radio,
    /// musica) em vez de interrompe-lo, para que o Kin-Kon seja ouvido por cima.
    ///
    /// A sessao NAO fica ativa o tempo todo: e ativada antes de tocar e
    /// desativada ao terminar, para nao abafar outro audio sem necessidade e
    /// para nao gastar bateria.
    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            #if swift(>=4.2)
            try session.setCategory(.playback, options: [.duckOthers])
            #else
            try session.setCategory(AVAudioSessionCategoryPlayback, with: [.duckOthers])
            #endif
        } catch let error {
            lastErrorDescription = "Sessao de audio: \(error.localizedDescription)"
        }
    }

    private func setSessionActive(_ active: Bool) {
        let session = AVAudioSession.sharedInstance()
        do {
            if active {
                try session.setActive(true)
            } else {
                #if swift(>=4.2)
                try session.setActive(false, options: [.notifyOthersOnDeactivation])
                #else
                try session.setActive(false, with: [.notifyOthersOnDeactivation])
                #endif
            }
        } catch let error {
            lastErrorDescription = "Ativacao de audio: \(error.localizedDescription)"
        }
    }

    // MARK: - Carregamento

    private func loadSound() {
        guard let url = Bundle.main.url(forResource: AudioService.soundFileName,
                                        withExtension: AudioService.soundFileExtension) else {
            isReady = false
            lastErrorDescription = "Arquivo \(AudioService.soundFileName).\(AudioService.soundFileExtension) nao encontrado no bundle."
            return
        }

        do {
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.numberOfLoops = 0
            newPlayer.volume = volume
            // Pre-carrega os buffers para que o disparo seja imediato.
            newPlayer.prepareToPlay()
            player = newPlayer
            isReady = true
            lastErrorDescription = nil
        } catch let error {
            isReady = false
            lastErrorDescription = "Carregamento do audio: \(error.localizedDescription)"
        }
    }

    /// Recarrega o arquivo (util depois de trocar o placeholder pelo audio real
    /// e reinstalar).
    func reload() {
        player?.stop()
        player = nil
        loadSound()
    }

    // MARK: - Reproducao

    /// Toca o Kin-Kon do inicio. Chamada tanto pelo disparo automatico quanto
    /// pelo botao TESTAR KIN-KON.
    func playKinKon() {
        guard let player = player else { return }

        setSessionActive(true)

        if player.isPlaying {
            player.stop()
        }
        player.currentTime = 0.0
        player.volume = volume
        player.play()
    }

    func stop() {
        player?.stop()
        setSessionActive(false)
    }

    // MARK: - AVAudioPlayerDelegate

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        // Libera o "duck" sobre o radio/musica assim que o alerta termina.
        setSessionActive(false)
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        if let error = error {
            lastErrorDescription = "Decodificacao: \(error.localizedDescription)"
        }
        setSessionActive(false)
    }
}
