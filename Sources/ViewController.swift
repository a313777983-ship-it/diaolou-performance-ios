import UIKit
import WebKit

class ViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private var webView: WKWebView!
    private let progressBar = UIProgressView(progressViewStyle: .default)
    private var progressObservation: NSKeyValueObservation?
    private let errorView = UIView()
    private let errorLabel = UILabel()

    // 线上手机端固定地址（自带 sharecode 参数过平台安全门，登录态 7 天免登录）
    private let mainURL = URL(string: "https://diaolou-performance.app.workbuddy.host/mobile.html?sharecode=5GKQRVV4EY")!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 13.0/255.0, green: 47.0/255.0, blue: 126.0/255.0, alpha: 1)

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = true
        webView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressBar.progressTintColor = UIColor(red: 29.0/255.0, green: 111.0/255.0, blue: 242.0/255.0, alpha: 1)
        progressBar.trackTintColor = .clear
        view.addSubview(progressBar)
        NSLayoutConstraint.activate([
            progressBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            progressBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 3)
        ])
        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, change in
            guard let p = change.newValue else { return }
            DispatchQueue.main.async {
                self?.progressBar.isHidden = p >= 1.0
                self?.progressBar.progress = Float(p)
            }
        }

        buildErrorView()
        loadMain()
    }

    private func buildErrorView() {
        errorView.backgroundColor = UIColor(red: 0.95, green: 0.97, blue: 0.99, alpha: 1)
        errorView.translatesAutoresizingMaskIntoConstraints = false
        errorView.isHidden = true
        view.addSubview(errorView)
        NSLayoutConstraint.activate([
            errorView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            errorView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            errorView.topAnchor.constraint(equalTo: view.topAnchor),
            errorView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let title = UILabel()
        title.text = "暂时连不上办公服务器"
        title.font = UIFont.boldSystemFont(ofSize: 20)
        title.textColor = UIColor.darkText
        title.textAlignment = .center

        errorLabel.text = "请检查手机网络（4G/5G 或 WiFi）后点下方重试。\n现在连的是云端服务器，跟你电脑开不开机无关。"
        errorLabel.font = UIFont.systemFont(ofSize: 14)
        errorLabel.textColor = UIColor.gray
        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center

        let btn = UIButton(type: .system)
        btn.setTitle("重新连接", for: .normal)
        btn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = UIColor(red: 29.0/255.0, green: 111.0/255.0, blue: 242.0/255.0, alpha: 1)
        btn.layer.cornerRadius = 12
        btn.addTarget(self, action: #selector(onRetry), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, errorLabel, btn])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        errorView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: errorView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: errorView.centerYAnchor),
            stack.widthAnchor.constraint(equalTo: errorView.widthAnchor, multiplier: 0.8),
            btn.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    @objc private func onRetry() {
        errorView.isHidden = true
        loadMain()
    }

    private func loadMain() {
        errorView.isHidden = true
        webView.load(URLRequest(url: mainURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20))
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        errorView.isHidden = true
        progressBar.isHidden = true
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { errorView.isHidden = false }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { errorView.isHidden = false }
    }

    // 电话、微信、外部浏览器链接直接交系统原生打开
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(), !["http", "https", "about", "data", "blob"].contains(scheme) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // window.open 外链（如下载文件/瑞幸页面）交 Safari 打开，避免 WebView 内打开死链
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
        return nil
    }
}
