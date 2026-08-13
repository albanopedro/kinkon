//
//  LocationService.swift
//  KinKon
//
//  Encapsula o CLLocationManager. Todas as APIs usadas aqui existem no
//  iOS 10.3.3 (a mais nova e `CLLocation.speedAccuracy`, iOS 10.0+).
//
//  Nao usa: showsBackgroundLocationIndicator (iOS 11+),
//           locationManagerDidChangeAuthorization(_:) (iOS 14+),
//           CLAccuracyAuthorization (iOS 14+),
//           CLLocationButton / mapas / rede.
//
//  Dialeto: Swift 4.0.
//

import Foundation
import CoreLocation

/// Estado do GPS, para exibicao na tela principal.
enum GPSStatus {
    case locationServicesDisabled
    case notDetermined
    case denied
    case searching
    case active

    var displayText: String {
        switch self {
        case .locationServicesDisabled: return "GPS DESLIGADO"
        case .notDetermined:            return "AGUARDANDO PERMISSAO"
        case .denied:                   return "PERMISSAO NEGADA"
        case .searching:                return "PROCURANDO SINAL"
        case .active:                   return "GPS OK"
        }
    }
}

protocol LocationServiceDelegate: AnyObject {
    /// Chamado a cada leitura aceita pelo filtro, com a velocidade ja em km/h.
    func locationService(_ service: LocationService, didUpdateSpeedKmh speedKmh: Double)
    /// Chamado quando o estado do GPS muda.
    func locationService(_ service: LocationService, didChangeStatus status: GPSStatus)
}

final class LocationService: NSObject, CLLocationManagerDelegate {

    /// Leituras mais antigas que isso sao descartadas (cache do CoreLocation).
    static let maxLocationAgeSeconds: TimeInterval = 5.0

    /// Sem leitura aceita por este tempo, o status volta para "procurando".
    static let signalTimeoutSeconds: TimeInterval = 8.0

    weak var delegate: LocationServiceDelegate?

    /// Filtro compartilhado com o modo de simulacao.
    let monitor = SpeedMonitor()

    private let manager = CLLocationManager()
    private var isRunning = false
    private var lastAcceptedAt: TimeInterval?

    private(set) var status: GPSStatus = .notDetermined {
        didSet {
            if status != oldValue {
                delegate?.locationService(self, didChangeStatus: status)
            }
        }
    }

    // MARK: - Ciclo de vida

    override init() {
        super.init()
        configureManager()
    }

    private func configureManager() {
        manager.delegate = self
        // Melhor precisao possivel para navegacao veicular. Exige que o app
        // esteja realmente em uso no carro, o que e o caso.
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .automotiveNavigation
        // CRITICO: sem isso o iOS pausa as atualizacoes quando acha que o
        // usuario parou, e o Kin-Kon deixaria de funcionar silenciosamente.
        manager.pausesLocationUpdatesAutomatically = false
    }

    // MARK: - Controle

    func requestAuthorization() {
        let current = CLLocationManager.authorizationStatus()
        if current == .notDetermined {
            // "Always" e necessario para continuar com a tela apagada.
            manager.requestAlwaysAuthorization()
        }
        refreshStatus()
    }

    func start() {
        guard !isRunning else { return }

        if !CLLocationManager.locationServicesEnabled() {
            status = .locationServicesDisabled
            return
        }

        let auth = CLLocationManager.authorizationStatus()
        if auth == .denied || auth == .restricted {
            status = .denied
            return
        }
        if auth == .notDetermined {
            manager.requestAlwaysAuthorization()
            status = .notDetermined
            return
        }

        // Atualizacoes em segundo plano. Disponivel desde o iOS 9.
        // Atribuir isto sem "location" em UIBackgroundModes lanca excecao,
        // por isso a verificacao no Info.plist antes.
        if auth == .authorizedAlways && LocationService.hasLocationBackgroundMode() {
            manager.allowsBackgroundLocationUpdates = true
        }

        monitor.reset()
        lastAcceptedAt = nil
        manager.startUpdatingLocation()
        isRunning = true
        status = .searching
    }

    func stop() {
        guard isRunning else { return }
        manager.stopUpdatingLocation()
        if LocationService.hasLocationBackgroundMode() {
            manager.allowsBackgroundLocationUpdates = false
        }
        isRunning = false
    }

    /// Reavalia o status sem depender de uma nova leitura. A tela principal
    /// chama isto periodicamente para detectar perda de sinal.
    func refreshStatus() {
        if !CLLocationManager.locationServicesEnabled() {
            status = .locationServicesDisabled
            return
        }
        // if/else em vez de switch: a enum CLAuthorizationStatus ganhou casos
        // em SDKs posteriores, e um switch exaustivo quebraria a compilacao
        // dependendo do Xcode usado.
        let auth = CLLocationManager.authorizationStatus()
        if auth == .denied || auth == .restricted {
            status = .denied
            return
        }
        if auth == .notDetermined {
            status = .notDetermined
            return
        }
        if let last = lastAcceptedAt,
           Date().timeIntervalSinceReferenceDate - last < LocationService.signalTimeoutSeconds {
            status = .active
        } else {
            status = .searching
        }
    }

    /// Le UIBackgroundModes do Info.plist do proprio bundle.
    private static func hasLocationBackgroundMode() -> Bool {
        guard let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] else {
            return false
        }
        return modes.contains("location")
    }

    // MARK: - CLLocationManagerDelegate

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }

        // Descarta leitura vinda do cache do sistema.
        let age = -location.timestamp.timeIntervalSinceNow
        if age > LocationService.maxLocationAgeSeconds { return }

        var speedAccuracy: Double = -1.0
        if #available(iOS 10.0, *) {
            speedAccuracy = location.speedAccuracy
        }

        let sample = SpeedSample(
            speedMps: location.speed,
            speedAccuracyMps: speedAccuracy,
            horizontalAccuracyM: location.horizontalAccuracy,
            timestamp: location.timestamp.timeIntervalSinceReferenceDate
        )

        guard let speedKmh = monitor.process(sample) else {
            // Leitura descartada pelo filtro: nao alimenta a maquina de estados.
            refreshStatus()
            return
        }

        lastAcceptedAt = Date().timeIntervalSinceReferenceDate
        status = .active
        delegate?.locationService(self, didUpdateSpeedKmh: speedKmh)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // kCLErrorDenied / kCLErrorLocationUnknown sao normais em tunel ou
        // garagem. Nao ha o que fazer alem de refletir no status.
        refreshStatus()
    }

    // Nome interno `auth` para nao sombrear a propriedade `status` (GPSStatus).
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization auth: CLAuthorizationStatus) {
        if auth == .authorizedAlways || auth == .authorizedWhenInUse {
            if !isRunning {
                start()
            } else if auth == .authorizedAlways && LocationService.hasLocationBackgroundMode() {
                manager.allowsBackgroundLocationUpdates = true
            }
        }
        refreshStatus()
    }
}
