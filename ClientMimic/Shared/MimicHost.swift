// The client app's side of the integration, reduced to what it does around the controller:
// get a session, build the Configuration, present PhotoVirtualTryOnViewController.
// Nothing here changes how the controller behaves. The two debug switches below set
// properties the controller already exposes.

import UIKit

@main
final class MimicAppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = MimicSceneDelegate.self
        return configuration
    }
}

final class MimicSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = UINavigationController(rootViewController: MimicHostViewController())
        window.makeKeyAndVisible()
        self.window = window
    }
}

final class MimicHostViewController: UIViewController {

    private var session: SwanSession? = SwanSession.restoreIfAlive()

    private let infoLabel = UILabel()
    private let sessionLabel = UILabel()
    private let openButton = UIButton(type: .system)
    private let signInButton = UIButton(type: .system)
    private let inspectableSwitch = UISwitch()
    private let dumpCropsSwitch = UISwitch()
    private let callbackLog = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Client mimic · \(MimicConfig.variant)"
        view.backgroundColor = .systemBackground

        infoLabel.numberOfLines = 0
        infoLabel.font = .preferredFont(forTextStyle: .footnote)
        infoLabel.textColor = .secondaryLabel
        infoLabel.text = """
        SDK: \(MimicConfig.sdkURL.absoluteString)
        Shop: \(MimicConfig.shopDomain) · gender: \(MimicConfig.gender ?? "nil") · height: \(MimicConfig.heightInCm.map(String.init) ?? "nil") · monthsBack: \(MimicConfig.monthsBack.map(String.init) ?? "client default (6)")
        Controller: client's PhotoVirtualTryOnViewController.swift (\(MimicConfig.variant.lowercased()))
        """

        sessionLabel.numberOfLines = 0
        sessionLabel.font = .preferredFont(forTextStyle: .headline)

        var openConfig = UIButton.Configuration.filled()
        openConfig.title = "Open Virtual Try-On"
        openConfig.cornerStyle = .large
        openButton.configuration = openConfig
        openButton.addTarget(self, action: #selector(openTryOn), for: .touchUpInside)

        var signInConfig = UIButton.Configuration.plain()
        signInConfig.title = "Sign in with another email"
        signInButton.configuration = signInConfig
        signInButton.addTarget(self, action: #selector(signIn), for: .touchUpInside)

        inspectableSwitch.isOn = true
        dumpCropsSwitch.isOn = false

        callbackLog.isEditable = false
        callbackLog.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        callbackLog.backgroundColor = .secondarySystemBackground
        callbackLog.layer.cornerRadius = 8
        callbackLog.text = "Component callbacks appear here.\n"

        let stack = UIStackView(arrangedSubviews: [
            infoLabel,
            sessionLabel,
            openButton,
            signInButton,
            row("Safari Web Inspector", inspectableSwitch),
            row("Save face crops to Documents", dumpCropsSwitch),
            callbackLog,
        ])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
        ])
        refreshSession()
    }

    private func row(_ text: String, _ toggle: UISwitch) -> UIView {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: .body)
        let row = UIStackView(arrangedSubviews: [label, toggle])
        row.axis = .horizontal
        return row
    }

    private func refreshSession() {
        if let session = session {
            let until = session.validUntil.map {
                DateFormatter.localizedString(from: $0, dateStyle: .none, timeStyle: .short)
            }
            sessionLabel.text = "Signed in: \(session.email)" + (until.map { " · until \($0)" } ?? "")
        } else {
            sessionLabel.text = "Not signed in"
        }
    }

    /// True when the token would not outlive a full run (scan, upload, build wait).
    private var sessionNeedsRenewal: Bool {
        guard let session = session else { return true }
        guard let until = session.validUntil else { return false }
        return until.timeIntervalSinceNow < SwanSessionConfig.renewMargin
    }

    @objc private func signIn() {
        presentSignIn(existing: nil, thenOpen: false)
    }

    private func presentSignIn(existing: SwanSession?, thenOpen: Bool) {
        let signIn = SwanSessionViewController(existing: existing)
        signIn.onSignedIn = { [weak self, weak signIn] newSession in
            self?.session = newSession
            self?.refreshSession()
            signIn?.dismiss(animated: true) {
                if thenOpen { self?.openTryOn() }
            }
        }
        present(signIn, animated: true)
    }

    @objc private func openTryOn() {
        guard let session = session, !sessionNeedsRenewal else {
            presentSignIn(existing: nil, thenOpen: true)
            return
        }

        // What the client's app does: build the Configuration and present the controller.
        let configuration: PhotoVirtualTryOnViewController.Configuration
        if let monthsBack = MimicConfig.monthsBack {
            configuration = .init(sdkURL: MimicConfig.sdkURL,
                                  userEmail: session.tokenEmail ?? session.email,
                                  shopDomain: MimicConfig.shopDomain,
                                  gender: MimicConfig.gender,
                                  sessionToken: session.token,
                                  heightInCm: MimicConfig.heightInCm,
                                  monthsBack: monthsBack,
                                  theme: MimicConfig.theme)
        } else {
            configuration = .init(sdkURL: MimicConfig.sdkURL,
                                  userEmail: session.tokenEmail ?? session.email,
                                  shopDomain: MimicConfig.shopDomain,
                                  gender: MimicConfig.gender,
                                  sessionToken: session.token,
                                  heightInCm: MimicConfig.heightInCm,
                                  theme: MimicConfig.theme)
        }

        let tryOn = PhotoVirtualTryOnViewController(configuration: configuration)
        tryOn.onComponentCallback = { [weak self] name, payload in
            self?.logCallback(name, payload)
        }

        // Debug switches only. viewDidLoad builds the web view and starts the load; both
        // properties are read later (inspector on attach, crops during the scan).
        tryOn.loadViewIfNeeded()
        tryOn.webView.isInspectable = inspectableSwitch.isOn
        tryOn.debugDumpCrops = dumpCropsSwitch.isOn

        let navigation = UINavigationController(rootViewController: tryOn)
        navigation.modalPresentationStyle = .fullScreen
        present(navigation, animated: true)
    }

    /// Names and keys only: payloads can carry signed URLs and the user's email.
    private func logCallback(_ name: String, _ payload: [String: Any]) {
        let keys = payload.keys.sorted().joined(separator: ", ")
        let line = "\(name) {\(keys)}"
        print("[mimic/callback] \(line)")
        callbackLog.text += line + "\n"
        callbackLog.scrollRangeToVisible(NSRange(location: callbackLog.text.count - 1, length: 1))
    }
}
