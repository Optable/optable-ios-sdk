//
//  EdgeAPI.swift
//  OptableSDK
//
//  Copyright © 2026 Optable Technologies, Inc. All rights reserved.
//

import Foundation
import WebKit

// MARK: - EdgeAPI
/**
 Real Time API

 For more info check:
 [](https://docs.optable.co/optable-documentation/guides/real-time-api-integrations-guide)

 */
final class EdgeAPI: Sendable {
    private static let kPassportHeader: String = "X-Optable-Visitor"
    private static let passportWait: TimeInterval = 2

    let storage: LocalStorage
    let config: OptableConfig

    /// The `User-Agent` sent with every request: `config.customUserAgent` when set, otherwise the WebView's
    /// user agent, resolved asynchronously on the main actor at init (nil until it arrives).
    var userAgent: String? {
        get { userAgentStore.withLock { $0 } }
        set { userAgentStore.withLock { $0 = newValue } }
    }

    private let userAgentStore: Locked<String?>

    /// The request fetching a passport while none is stored, and the requests waiting to send the one it stores.
    private let passportFetch = Locked<(id: UUID, waiting: [@Sendable () -> Void])?>(nil)

    private let jsonEncoder = JSONEncoder()

    init(_ config: OptableConfig) {
        self.config = config
        self.storage = LocalStorage(config)
        self.userAgentStore = Locked(config.customUserAgent)

        if config.customUserAgent == nil {
            let userAgentStore = self.userAgentStore
            Task { @MainActor in
                let realUserAgent = await EdgeAPI.webViewUserAgent()
                userAgentStore.withLock { $0 = realUserAgent }
            }
        }
    }

    // MARK: Endpoints
    func identify(ids: [OptableIdentifier]) throws -> URLRequest? {
        guard let url = buildEdgeAPIURL(endpoint: "identify") else { return nil }
        let jsonData = try jsonEncoder.encode(ids.filter({ $0.extendedIdentifier.isEmpty == false }))
        let request = try buildRequest(.POST, url: url, headers: resolveHeaders(), data: jsonData)
        return request
    }

    func profile(traits: [String: Any], id: OptableIdentifier? = nil, neighbors: [OptableIdentifier] = [], hids: [OptableIdentifier] = []) throws -> URLRequest? {
        guard var url = buildEdgeAPIURL(endpoint: "profile") else { return nil }

        var payload: [String: Any] = ["traits": traits]

        if let id = id?.extendedIdentifier, id.isEmpty == false {
            payload["id"] = id
        }

        // The DCN rejects the whole call over the limit, so the extra neighbors are dropped instead
        let neighbors = neighbors
            .map({ $0.extendedIdentifier })
            .filter({ $0.isEmpty == false })
            .prefix(OptableSDK.maxProfileNeighbors)

        if neighbors.isEmpty == false {
            payload["neighbors"] = Array(neighbors)
        }

        var queryItems = hids
            .map({ $0.extendedIdentifier })
            .filter({ $0.isEmpty == false })
            .compactMap({ URLQueryItem(name: "hid", value: $0) })

        queryItems.append(contentsOf: resolverContextQueryItems())

        url.compatAppend(queryItems: queryItems)

        let request = try buildRequest(.POST, url: url, headers: resolveHeaders(), obj: payload)
        return request
    }

    func targeting(ids: [OptableIdentifier], hids: [OptableIdentifier]) throws -> URLRequest? {
        guard var url = buildEdgeAPIURL(endpoint: "targeting") else { return nil }

        var queryItems = ids
            .map({ $0.extendedIdentifier })
            .filter({ $0.isEmpty == false })
            .compactMap({ URLQueryItem(name: "id", value: $0) })
        
        let hidQueryItems = hids
            .map({ $0.extendedIdentifier })
            .filter({ $0.isEmpty == false })
            .compactMap({ URLQueryItem(name: "hid", value: $0) })

        queryItems.append(contentsOf: hidQueryItems)
        queryItems.append(contentsOf: resolverContextQueryItems())

        url.compatAppend(queryItems: queryItems)

        let request = try buildRequest(.GET, url: url, headers: resolveHeaders())
        return request
    }

    func witness(event: String, properties: [String: Any]) throws -> URLRequest? {
        guard let url = buildEdgeAPIURL(endpoint: "witness") else { return nil }
        let request = try buildRequest(.POST, url: url, headers: resolveHeaders(), obj: ["event": event, "properties": properties])
        return request
    }
}

// MARK: - Dispatch
extension EdgeAPI {
    private enum Turn {
        case send, lead, wait
    }

    /// Sends `request` with the stored passport, and stores the passport the edge answers with.
    ///
    /// The edge mints a new visitor for every request that carries no passport. While none is stored, one request
    /// goes out alone and the others wait to send the passport it stores, so calls made together on a first launch
    /// share one visitor. When that request fails, or has not answered within `passportWait`, the next one leads.
    func dispatch(request: URLRequest, completionHandler: @escaping @Sendable (Data?, URLResponse?, Error?) -> Void) {
        let fetchID = UUID()
        let turn = passportFetch.withLock { fetch -> Turn in
            if storage.getPassport() != nil {
                return .send
            }
            if fetch == nil {
                fetch = (fetchID, [])
                return .lead
            }
            fetch?.waiting.append { [self] in dispatch(request: request, completionHandler: completionHandler) }
            return .wait
        }

        switch turn {
        case .send:
            send(request, completionHandler: completionHandler)
        case .lead:
            DispatchQueue.global().asyncAfter(deadline: .now() + Self.passportWait) { [self] in releaseWaiting(fetchID) }
            // Once another request has taken the lead, a late answer must not replace the passport it stored.
            let storesPassport: @Sendable () -> Bool = { [self] in
                passportFetch.withLock { $0?.id == fetchID } || storage.getPassport() == nil
            }
            send(request, storesPassport: storesPassport) { [self] data, response, error in
                releaseWaiting(fetchID)
                completionHandler(data, response, error)
            }
        case .wait:
            break
        }
    }

    private func releaseWaiting(_ fetchID: UUID) {
        let waiting = passportFetch.withLock { fetch -> [@Sendable () -> Void] in
            guard let current = fetch, current.id == fetchID else { return [] }
            fetch = nil
            return current.waiting
        }
        waiting.forEach { $0() }
    }

    private func send(
        _ request: URLRequest,
        storesPassport: @escaping @Sendable () -> Bool = { true },
        completionHandler: @escaping @Sendable (Data?, URLResponse?, Error?) -> Void
    ) {
        // A request that waited was built before the passport it should carry was stored.
        var request = request
        if let passport = storage.getPassport() {
            request.setValue(passport, forHTTPHeaderField: Self.kPassportHeader)
        }

        URLSession.shared.dataTask(with: request) { [storage] data, response, error in
            guard let res = response as? HTTPURLResponse, error == nil else {
                completionHandler(data, response, error)
                return
            }
            guard 200 ..< 300 ~= res.statusCode else {
                completionHandler(data, response, error)
                return
            }
            if let passport = res.value(forHTTPHeaderField: Self.kPassportHeader), storesPassport() {
                storage.setPassport(passport)
            }
            completionHandler(data, response, error)
        }.resume()
    }
}

// MARK: - Private
extension EdgeAPI {
    /// The WebView user agent lookup shared by every EdgeAPI in the process.
    @MainActor
    private static var webViewUserAgentTask: Task<String, Never>?

    /// Returns the WebView's user agent, creating at most one WebView per process however many SDK instances
    /// ask for it. An empty result is not kept, so the next instance tries again.
    @MainActor
    private static func webViewUserAgent() async -> String {
        if let task = webViewUserAgentTask {
            return await task.value
        }
        let task = Task { await resolveWebViewUserAgent() }
        webViewUserAgentTask = task
        let userAgent = await task.value
        if userAgent.isEmpty {
            webViewUserAgentTask = nil
        }
        return userAgent
    }

    /// Reads `navigator.userAgent` from a hidden, throwaway WKWebView attached to the key window.
    /// Returns an empty string when the WebView cannot provide one.
    @MainActor
    private static func resolveWebViewUserAgent() async -> String {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        let webView = WKWebView(frame: UIScreen.main.bounds)

        webView.isHidden = true
        window?.addSubview(webView)
        defer {
            webView.stopLoading()
            webView.removeFromSuperview()
        }

        webView.loadHTMLString("<html></html>", baseURL: nil)

        let userAgent = try? await webView.evaluateJavaScript("navigator.userAgent")
        return (userAgent as? String) ?? ""
    }

    /// The app, user agent and ID5 signature that targeting and profile send for identity resolution on the DCN.
    func resolverContextQueryItems() -> [URLQueryItem] {
        var queryItems: [URLQueryItem] = []

        if let bundle = Bundle.main.bundleIdentifier {
            queryItems.append(URLQueryItem(name: "bundle", value: bundle))
        }

        if let ver = Bundle.main.appVersionString {
            queryItems.append(URLQueryItem(name: "ver", value: ver))
        }

        if let userAgent {
            queryItems.append(URLQueryItem(name: "ua", value: userAgent))
        }

        if let id5Signature = storage.getID5Signature() {
            queryItems.append(URLQueryItem(name: "id5_signature", value: id5Signature))
        }

        return queryItems
    }

    func resolveHeaders() -> HTTPHeaders {
        var headers = HTTPHeaders()
        headers[.accept] = "application/json"
        headers[.contentType] = "application/json"

        if let userAgent {
            headers[.userAgent] = userAgent
        }

        if let origin = config.origin, origin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false {
            headers[.origin] = origin
        }

        if let apiKey = config.apiKey {
            headers[.authorization] = "Bearer \(apiKey)"
        }

        if let passport: String = storage.getPassport() {
            headers[Self.kPassportHeader] = passport
        }

        return headers
    }

    private func buildRequest(_ method: HTTPMethod, url: URL, headers: HTTPHeaders, obj: Any? = nil) throws -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue

        if let obj = obj {
            let reqBodyJSON = try JSONSerialization.data(withJSONObject: obj, options: [])
            request.httpBody = reqBodyJSON
        }

        for (key, value) in headers.asDict {
            request.addValue(value, forHTTPHeaderField: key)
        }

        return request
    }

    private func buildRequest(_ method: HTTPMethod, url: URL, headers: HTTPHeaders, data: Data? = nil) throws -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue

        if let data {
            request.httpBody = data
        }

        for (key, value) in headers.asDict {
            request.addValue(value, forHTTPHeaderField: key)
        }

        return request
    }

    func buildEdgeAPIURL(endpoint: String) -> URL? {
        var components = URLComponents()
        components.scheme = config.insecure ? "http" : "https"
        components.host = config.host
        components.path = "/\(config.path)/\(endpoint)"
        components.queryItems = [
            .init(name: "t", value: config.tenant),
            .init(name: "o", value: config.originSlug),
            .init(name: "osdk", value: OptableSDK.version),
        ]

        if let reg = config.reg {
            components.queryItems?.append(.init(name: "reg", value: reg))
        }

        if let gdprConsent = config.gdprConsent, let gdpr = config.gdpr?.boolValue {
            components.queryItems?.append(contentsOf: [
                .init(name: "gdpr_consent", value: gdprConsent),
                .init(name: "gdpr", value: "\(gdpr ? 1 : 0)"),
            ])
        } else if let globalGDPRConsent = IABConsent.gdprTC, let globalGDPR = IABConsent.gdprApplies {
            components.queryItems?.append(contentsOf: [
                .init(name: "gdpr_consent", value: globalGDPRConsent),
                .init(name: "gdpr", value: "\(globalGDPR ? 1 : 0)"),
            ])
        }

        // The CMP's section IDs are only used with the CMP's GPP string, never with one set in config.
        var gppSid = config.gppSid

        if let gpp = config.gpp {
            components.queryItems?.append(
                .init(name: "gpp", value: gpp)
            )
        } else if let globalGPP = IABConsent.gppTC {
            components.queryItems?.append(
                .init(name: "gpp", value: globalGPP)
            )
            gppSid = gppSid ?? IABConsent.gppSid
        }

        if let gppSid {
            components.queryItems?.append(
                .init(name: "gpp_sid", value: gppSid)
            )
        }

        return components.url
    }
}
