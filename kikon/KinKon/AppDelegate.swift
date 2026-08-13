//
//  AppDelegate.swift
//  KinKon
//
//  Sem SceneDelegate (iOS 13+), sem storyboard principal. A janela e a
//  hierarquia de telas sao criadas em codigo, o que evita qualquer problema de
//  formato de .storyboard entre versoes de Xcode.
//
//  Dialeto: Swift 4.0.
//

import UIKit

// A chave de launchOptions mudou de nome em Swift 4.2 / SDK do iOS 12.
// O typealias mantem uma unica assinatura valida nos dois toolchains.
#if swift(>=4.2)
typealias KKLaunchOptionsKey = UIApplication.LaunchOptionsKey
#else
typealias KKLaunchOptionsKey = UIApplicationLaunchOptionsKey
#endif

// MARK: - Tema

/// Paleta e fontes. Alto contraste, pensado para leitura rapida no painel de
/// um carro sob luz do sol.
struct Theme {
    static let background     = UIColor(red: 0.04, green: 0.04, blue: 0.05, alpha: 1.0)
    static let panel          = UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1.0)
    static let primaryText    = UIColor(red: 0.96, green: 0.96, blue: 0.96, alpha: 1.0)
    static let secondaryText  = UIColor(red: 0.62, green: 0.62, blue: 0.66, alpha: 1.0)
    static let armed          = UIColor(red: 0.20, green: 0.82, blue: 0.36, alpha: 1.0)
    static let triggered      = UIColor(red: 1.00, green: 0.31, blue: 0.20, alpha: 1.0)
    static let disabled       = UIColor(red: 0.45, green: 0.45, blue: 0.48, alpha: 1.0)
    static let accent         = UIColor(red: 0.25, green: 0.55, blue: 1.00, alpha: 1.0)

    /// Fonte com digitos de largura fixa, para o mostrador nao "tremer" ao
    /// trocar de numero. `monospacedDigitSystemFont` existe desde o iOS 9.0.
    static func speedFont(size: CGFloat) -> UIFont {
        #if swift(>=4.0)
        return UIFont.monospacedDigitSystemFont(ofSize: size, weight: UIFont.Weight.bold)
        #else
        return UIFont.monospacedDigitSystemFont(ofSize: size, weight: UIFontWeightBold)
        #endif
    }
}

// MARK: - Servicos compartilhados

/// Container simples com as instancias unicas usadas pelas telas.
/// Nao e um framework de injecao de dependencia: e so um lugar previsivel
/// para guardar tres objetos, mantendo a estrutura de arquivos da spec.
final class KinKonServices {

    static let shared = KinKonServices()

    let controller = KinKonController()
    let audio = AudioService()
    let location = LocationService()

    /// Quando `true`, as leituras reais de GPS sao ignoradas e apenas o modo
    /// de simulacao alimenta a maquina de estados.
    var isSimulating = false

    var settings: KinKonSettings {
        didSet { applySettings() }
    }

    private init() {
        settings = KinKonSettings.load()
        applySettings()
    }

    /// Propaga as configuracoes para a maquina de estados e para o audio,
    /// e persiste em NSUserDefaults.
    func applySettings() {
        controller.apply(settings: settings)
        audio.volume = settings.volume
        settings.save()
    }

    /// Ponto unico de disparo do som, usado pelo GPS e pela simulacao.
    /// - Returns: `true` se o Kin-Kon tocou nesta leitura.
    @discardableResult
    func handleSpeed(_ speedKmh: Double) -> Bool {
        if controller.update(speedKmh: speedKmh) {
            audio.playKinKon()
            return true
        }
        return false
    }
}

// MARK: - AppDelegate

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [KKLaunchOptionsKey: Any]?) -> Bool {

        let services = KinKonServices.shared

        let main = MainViewController()
        let navigation = UINavigationController(rootViewController: main)
        navigation.navigationBar.barStyle = .black
        navigation.navigationBar.isTranslucent = false
        navigation.navigationBar.barTintColor = Theme.panel
        navigation.navigationBar.tintColor = Theme.accent

        let window = UIWindow(frame: UIScreen.main.bounds)
        window.backgroundColor = Theme.background
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        self.window = window

        // O aparelho fica ligado no USB do carro: manter a tela acesa e
        // desejavel. O app continua funcionando se a tela apagar.
        application.isIdleTimerDisabled = true

        services.location.requestAuthorization()
        services.location.start()

        // Se o sistema relancou o app por causa de um evento de localizacao,
        // as atualizacoes precisam ser religadas explicitamente.
        if let options = launchOptions, options[locationLaunchKey()] != nil {
            services.location.start()
        }

        return true
    }

    private func locationLaunchKey() -> KKLaunchOptionsKey {
        #if swift(>=4.2)
        return UIApplication.LaunchOptionsKey.location
        #else
        return UIApplicationLaunchOptionsKey.location
        #endif
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Reavalia permissao/sinal ao voltar das Ajustes do sistema.
        KinKonServices.shared.location.refreshStatus()
    }

    func applicationWillTerminate(_ application: UIApplication) {
        KinKonServices.shared.settings.save()
    }
}
