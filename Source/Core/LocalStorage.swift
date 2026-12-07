//
//  LocalStorage.swift
//  OptableSDK
//
//  Copyright © 2020 Optable Technologies Inc. All rights reserved.
//  See LICENSE for details.
//

import Foundation

/**
 The OptableSDK keeps some state in UserDefaults (https://developer.apple.com/documentation/foundation/userdefaults), a key/value store persisted across launches of the app. The state is therefore unique to the app+device, and not globally unique to the app across devices.

 `Sendable`: every stored property is immutable, `UserDefaults` is thread-safe, and targeting reads and writes
 are serialized by `lock`.
 */
final class LocalStorage: NSObject, Sendable {
    let keyPfx: String = "OPTABLE"

    private let config: OptableConfig
    private let lock = NSLock()

    init(_ config: OptableConfig) {
        self.config = config
    }

    /// The keys are derived from the config on every access, not once at init: `host`, `tenant` and `originSlug`
    /// can change after init, and each DCN's passport and targeting must stay under its own keys.
    var passportKey: String { keyPfx + "_PASS_" + storageKey }
    var targetingKey: String { keyPfx + "_TGT_" + storageKey }
    var targetingStoredAtKey: String { targetingKeys.storedAt }

    func getPassport() -> String? {
        return UserDefaults.standard.string(forKey: passportKey)
    }

    func setPassport(_ passport: String) {
        UserDefaults.standard.set(passport, forKey: passportKey)
    }

    /// Returns the stored targeting entry while it is younger than `cacheTTL`. An expired entry is removed
    /// from storage and reported as absent.
    func getTargeting(cacheTTL: TimeInterval) -> OptableTargeting? {
        let keys = targetingKeys
        return lock.synchronized {
            guard let targetingData = UserDefaults.standard.object(forKey: keys.data) as? [String: Any] else {
                return nil
            }

            guard isTargetingFresh(keys, cacheTTL: cacheTTL) else {
                removeTargetingEntry(keys)
                return nil
            }

            return OptableTargeting(
                optableTargeting: targetingData,
                gamTargetingKeywords: UserDefaults.standard.object(forKey: keys.gamTargetingKeywords) as? [String: Any],
                ortb2: UserDefaults.standard.string(forKey: keys.ortb2)
            )
        }
    }

    func setTargeting(_ targeting: OptableTargeting) {
        let keys = targetingKeys
        lock.synchronized {
            // Decompose object explicitly
            // Because Codable/NSSecureCoding does not support heterogeneous containers such as NSDictionary([String: Any])
            // However UserDefaults does support
            UserDefaults.standard.setValue(Date().timeIntervalSince1970, forKey: keys.storedAt)
            UserDefaults.standard.setValue(targeting.targetingData, forKey: keys.data)
            UserDefaults.standard.setValue(targeting.gamTargetingKeywords, forKey: keys.gamTargetingKeywords)
            UserDefaults.standard.setValue(targeting.ortb2, forKey: keys.ortb2)
        }
    }

    func clearTargeting() {
        let keys = targetingKeys
        lock.synchronized { removeTargetingEntry(keys) }
    }
    
    func getID5Signature() -> String? {
        UserDefaults.standard.string(forKey: targetingKeys.id5Signature)
    }
    
    func setID5Signature(_ signature: String?) {
        UserDefaults.standard.set(signature, forKey: targetingKeys.id5Signature)
    }

    /// The UserDefaults keys of one targeting entry, read once per call so a config change mid-call can't split it.
    private struct TargetingKeys {
        let data: String
        let gamTargetingKeywords: String
        let ortb2: String
        let id5Signature: String
        let storedAt: String
    }

    private var targetingKeys: TargetingKeys {
        let base = targetingKey
        return TargetingKeys(
            data: base + "_targetingData",
            gamTargetingKeywords: base + "_gamTargetingKeywords",
            ortb2: base + "_ortb2",
            id5Signature: base + "_id5Signature",
            storedAt: base + "_storedAt"
        )
    }

    /// Unique to the host+tenant+source the config currently points at.
    private var storageKey: String {
        [config.host, config.tenant, config.originSlug]
            .joined(separator: "/")
            .data(using: .utf8)?
            .base64EncodedString() ?? "UNKNOWN"
    }

    /// Removes every key of the targeting entry.
    private func removeTargetingEntry(_ keys: TargetingKeys) {
        UserDefaults.standard.removeObject(forKey: keys.data)
        UserDefaults.standard.removeObject(forKey: keys.gamTargetingKeywords)
        UserDefaults.standard.removeObject(forKey: keys.ortb2)
        UserDefaults.standard.removeObject(forKey: keys.id5Signature)
        UserDefaults.standard.removeObject(forKey: keys.storedAt)
    }

    /// Whether the stored targeting entry was fetched recently enough to still be served, per `cacheTTL`. The caller must hold `lock`.
    private func isTargetingFresh(_ keys: TargetingKeys, cacheTTL: TimeInterval) -> Bool {
        // NOTE: A missing timestamp means the entry predates cache expiry support, so its age is unknowable - treat it as expired.
        guard let storedAt = UserDefaults.standard.object(forKey: keys.storedAt) as? TimeInterval else {
            return false
        }
        
        let age = Date().timeIntervalSince1970 - storedAt
        
        return age >= 0 && age < cacheTTL
    }
}
