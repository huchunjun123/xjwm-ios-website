import UIKit
import Capacitor
import WebKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and invalidate graphics rendering callbacks. Games should use this method to pause the game.
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        // Called as part of the transition from the background to the active state; here you can undo many of the changes made on entering the background.
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Restart any tasks that were paused (or not yet started) while the application was inactive. If the application was previously in the background, optionally refresh the user interface.
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
    }

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        // Called when the app was launched with a url. Feel free to add additional processing here,
        // but if you want the App API to support tracking app url opens, make sure to keep this call
        return ApplicationDelegateProxy.shared.application(app, open: url, options: options)
    }

    func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void) -> Bool {
        // Called when the app was launched with an activity, including Universal Links.
        // Feel free to add additional processing here, but if you want the App API to support
        // tracking app url opens, make sure to keep this call
        return ApplicationDelegateProxy.shared.application(application, continue: userActivity, restorationHandler: restorationHandler)
    }

}

/// 让站点的远程首页加载期间显示品牌加载页（而不是纯白屏），并在加载过慢时提供「重新加载」。
class WebsiteBridgeViewController: CAPBridgeViewController {
    private let loadingOverlay = UIView()
    private let loadingLogo = UIImageView()
    private let titleLabel = UILabel()
    private let statusLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .large)
    private let retryButton = UIButton(type: .system)
    private var pollTimer: Timer?
    private var loadStartedAt = Date()
    private var overlayAttached = false
    private var didReveal = false

    override func viewDidLoad() {
        super.viewDidLoad()
        buildOverlay()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        attachOverlayIfNeeded()
        startPolling()
    }

    private func buildOverlay() {
        loadingOverlay.backgroundColor = .white
        loadingOverlay.translatesAutoresizingMaskIntoConstraints = false

        loadingLogo.image = UIImage(named: "LoadingLogo")
        loadingLogo.contentMode = .scaleAspectFit
        loadingLogo.translatesAutoresizingMaskIntoConstraints = false
        loadingLogo.layer.cornerRadius = 28
        loadingLogo.layer.masksToBounds = true
        loadingLogo.layer.borderWidth = 0.5
        loadingLogo.layer.borderColor = UIColor(white: 0, alpha: 0.08).cgColor

        titleLabel.text = "星际文明建设"
        titleLabel.font = .systemFont(ofSize: 22, weight: .bold)
        titleLabel.textColor = UIColor(red: 0.07, green: 0.11, blue: 0.32, alpha: 1)
        titleLabel.textAlignment = .center

        statusLabel.text = "正在连接星际文明建设网站……"
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.textColor = UIColor(white: 0.38, alpha: 1)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0

        spinner.color = UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: 1)
        spinner.hidesWhenStopped = false
        spinner.startAnimating()

        if #available(iOS 15.0, *) {
            var cfg = UIButton.Configuration.filled()
            cfg.title = "重新加载"
            cfg.baseBackgroundColor = UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: 1)
            cfg.baseForegroundColor = .white
            cfg.cornerStyle = .capsule
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 28, bottom: 10, trailing: 28)
            retryButton.configuration = cfg
        } else {
            retryButton.setTitle("重新加载", for: .normal)
            retryButton.setTitleColor(.white, for: .normal)
            retryButton.backgroundColor = UIColor(red: 0.15, green: 0.39, blue: 0.92, alpha: 1)
            retryButton.layer.cornerRadius = 20
            retryButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 28, bottom: 10, right: 28)
        }
        retryButton.isHidden = true
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [loadingLogo, titleLabel, statusLabel, spinner, retryButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        loadingOverlay.addSubview(stack)

        NSLayoutConstraint.activate([
            loadingLogo.widthAnchor.constraint(equalToConstant: 128),
            loadingLogo.heightAnchor.constraint(equalToConstant: 128),
            stack.centerXAnchor.constraint(equalTo: loadingOverlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: loadingOverlay.centerYAnchor, constant: -30),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: loadingOverlay.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: loadingOverlay.trailingAnchor, constant: -24)
        ])
    }

    private func attachOverlayIfNeeded() {
        guard !overlayAttached, let host = view.window ?? view.superview else { return }
        overlayAttached = true
        host.addSubview(loadingOverlay)
        NSLayoutConstraint.activate([
            loadingOverlay.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            loadingOverlay.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            loadingOverlay.topAnchor.constraint(equalTo: host.topAnchor),
            loadingOverlay.bottomAnchor.constraint(equalTo: host.bottomAnchor)
        ])
        host.bringSubviewToFront(loadingOverlay)
    }

    private func startPolling() {
        pollTimer?.invalidate()
        loadStartedAt = Date()
        retryButton.isHidden = true
        if !didReveal {
            spinner.startAnimating()
            statusLabel.text = "正在连接星际文明建设网站……"
        }
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            self?.checkLoadState()
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
        checkLoadState()
    }

    private func checkLoadState() {
        guard !didReveal else { return }
        let elapsed = Date().timeIntervalSince(loadStartedAt)
        if elapsed >= 0.6, let webView = webView, let host = webView.url?.host, host.contains("xjwmjs.com") {
            webView.evaluateJavaScript("document.readyState") { [weak self] result, _ in
                guard let self = self, !self.didReveal else { return }
                guard Date().timeIntervalSince(self.loadStartedAt) >= 0.6 else { return }
                if let state = result as? String, state == "interactive" || state == "complete" {
                    self.revealWebView()
                }
            }
        }
        if elapsed > 20 {
            statusLabel.text = "网络较慢，仍在加载……"
            retryButton.isHidden = false
        } else if elapsed > 8 {
            statusLabel.text = "正在连接星际文明建设网站……（首次加载稍慢）"
        }
    }

    private func revealWebView() {
        guard !didReveal else { return }
        didReveal = true
        pollTimer?.invalidate()
        pollTimer = nil
        UIView.animate(withDuration: 0.25, animations: {
            self.loadingOverlay.alpha = 0
        }, completion: { _ in
            self.loadingOverlay.removeFromSuperview()
            self.loadingOverlay.alpha = 1
            self.overlayAttached = false
        })
    }

    @objc private func retryTapped() {
        didReveal = false
        loadStartedAt = Date()
        statusLabel.text = "正在重新连接星际文明建设网站……"
        retryButton.isHidden = true
        spinner.startAnimating()
        if let webView = webView, webView.url != nil {
            webView.reload()
        } else if let webView = webView {
            webView.load(URLRequest(url: URL(string: "https://xjwmjs.com/")!))
        }
        if pollTimer == nil { startPolling() }
    }
}
