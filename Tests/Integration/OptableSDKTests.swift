//
//  OptableSDKTests.swift
//  OptableSDKTests
//
//  Copyright © 2020 Optable Technologies Inc. All rights reserved.
//  See LICENSE for details.
//

@testable import OptableSDK
import XCTest

// MARK: - OptableSDKTests
class OptableSDKTests: XCTestCase {
    let defaultConfig = OptableConfig(tenant: T.api.tenant.prebidtest, originSlug: T.api.slug.iosSDK, insecure: false, customUserAgent: T.api.userAgent)
    lazy var sdk = OptableSDK(config: defaultConfig)

    lazy var identifyExpectation = expectation(description: "identify-delegate-expectation")
    lazy var targetExpectation = expectation(description: "target-delegate-expectation")
    lazy var witnessExpectation = expectation(description: "witness-delegate-expectation")
    lazy var profileExpectation = expectation(description: "profile-delegate-expectation")

    @MainActor
    override func setUp() async throws {
        sdk.delegate = self
    }

    // MARK: Identify
    func test_identify_async() async throws {
        let response = try await sdk.identify([.emailAddress("test@test.com")])
        XCTAssert(response.allHeaderFields.keys.contains("x-optable-visitor"))
        XCTAssert(response.statusCode == 200)
    }

    func test_identify_callback() throws {
        let expectation = expectation(description: "identify-callback-expectation")
        try sdk.identify([.emailAddress("test@test.com")]) { result in
            switch result {
            case let .success(response):
                XCTAssert(response.allHeaderFields.keys.contains("x-optable-visitor"))
                XCTAssert(response.statusCode == 200)
            case let .failure(failure):
                XCTFail("Expected success, got error: \(failure)")
            }
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 10)
    }

    func test_identify_delegate() throws {
        try sdk.identify([OptableSDKIdentifier(type: .emailAddress, value: "test@test.com", customIdx: nil)])
        wait(for: [identifyExpectation], timeout: 10)
    }

    // MARK: Target
    func test_target_async() async throws {
        let response = try await sdk.targeting([.emailAddress("test@test.com")])
        XCTAssert(response.targetingData.keys.isEmpty == false)
    }

    func test_target_callback() throws {
        let expectation = expectation(description: "target-callback-expectation")
        try sdk.targeting([.emailAddress("test@test.com")], completion: { result in
            switch result {
            case let .success(response):
                XCTAssert(response.targetingData.keys.isEmpty == false)
            case let .failure(failure):
                XCTFail("Expected success, got error: \(failure)")
            }
            expectation.fulfill()
        })
        wait(for: [expectation], timeout: 10)
    }

    func test_target_delegate() throws {
        try sdk.targeting([OptableSDKIdentifier(type: .emailAddress, value: "test@test.com", customIdx: nil)], hids: [OptableSDKIdentifier(type: .emailAddress, value: "test@test.com", customIdx: nil)])
        wait(for: [targetExpectation], timeout: 10)
    }
    
    func test_targetingFromCache_and_targetingClearCache() {
        let config = OptableConfig(tenant: T.api.tenant.prebidtest, originSlug: T.api.slug.iosSDK)
        let sdk = OptableSDK(config: config)

        // Seed storage directly
        let expected = OptableTargeting(
            optableTargeting: ["foo": "bar"],
            gamTargetingKeywords: ["ks": "id1,id2"],
            ortb2: "{\"user\":{}}"
        )
        sdk.api.storage.setTargeting(expected)

        // Read through SDK wrapper
        let fromCache = sdk.targetingFromCache()
        XCTAssertNotNil(fromCache)
        XCTAssertEqual(fromCache!.targetingData as? [String: String], ["foo": "bar"])
        XCTAssertEqual(fromCache!.gamTargetingKeywords as? [String: String], ["ks": "id1,id2"])
        XCTAssertEqual(fromCache!.ortb2, "{\"user\":{}}")

        // Clear and verify empty
        sdk.targetingClearCache()
        XCTAssertNil(sdk.targetingFromCache())
    }

    func test_targetingFromCache_usesCurrentConfigCacheTTL() {
        let config = OptableConfig(tenant: T.api.tenant.prebidtest, originSlug: T.api.slug.iosSDK, cacheTTL: 60)
        let sdk = OptableSDK(config: config)

        // Seed storage with an entry that is 90 seconds old
        sdk.api.storage.setTargeting(OptableTargeting(optableTargeting: ["foo": "bar"]))
        UserDefaults.standard.setValue(Date().timeIntervalSince1970 - 90, forKey: sdk.api.storage.targetingStoredAtKey)

        // Raising the TTL after init keeps the entry readable
        config.cacheTTL = 120
        XCTAssertNotNil(sdk.targetingFromCache())

        // Lowering it below the entry's age expires it
        config.cacheTTL = 60
        XCTAssertNil(sdk.targetingFromCache())
    }

    // MARK: Witness
    func test_witness_async() async throws {
        let response: HTTPURLResponse = try await sdk.witness(event: "test", properties: ["integration-test-witness": "integration-test-witness-value"])
        XCTAssert(response.allHeaderFields.keys.contains("x-optable-visitor"))
        XCTAssert(response.statusCode == 200)
    }

    func test_witness_callbacks() throws {
        let expectation = expectation(description: "witness-callback-expectation")
        try sdk.witness(event: "test", properties: ["integration-test-witness": "integration-test-witness-value"], { result in
            switch result {
            case let .success(response):
                XCTAssert(response.allHeaderFields.keys.contains("x-optable-visitor"))
                XCTAssert(response.statusCode == 200)
            case let .failure(failure):
                XCTFail("Expected success, got error: \(failure)")
            }
            expectation.fulfill()
        })
        wait(for: [expectation], timeout: 10)
    }

    func test_witness_delegate() throws {
        try sdk.witness(event: "test", properties: ["integration-test-witness": "integration-test-witness-value"])
        wait(for: [witnessExpectation], timeout: 10)
    }

    // MARK: Profile
    func test_profile_async() async throws {
        let response = try await sdk.profile(traits: ["integration-test-profile": "integration-test-profile-value"])
        XCTAssert(response.targetingData.keys.isEmpty == false)
    }

    func test_profile_callbacks() throws {
        let expectation = expectation(description: "profile-callback-expectation")
        try sdk.profile(traits: ["integration-test-profile": "integration-test-profile-value"], { result in
            switch result {
            case let .success(response):
                XCTAssert(response.targetingData.keys.isEmpty == false)
            case let .failure(failure):
                XCTFail("Expected success, got error: \(failure)")
            }
            expectation.fulfill()
        })
        wait(for: [expectation], timeout: 10)
    }

    func test_profile_delegate() throws {
        try sdk.profile(traits: ["integration-test-profile": "integration-test-profile-value"], identifier: nil, neighbors: [OptableSDKIdentifier(type: .emailAddress, value: "test@test.com", customIdx: nil)])
        wait(for: [profileExpectation], timeout: 10)
    }
}

// MARK: - OptableDelegate
extension OptableSDKTests: OptableDelegate {
    func identifyOk(_ result: HTTPURLResponse) {
        XCTAssert(result.allHeaderFields.keys.contains("x-optable-visitor"))
        XCTAssert(result.statusCode == 200)
        identifyExpectation.fulfill()
    }

    func identifyErr(_ error: NSError) {
        XCTFail("Expected success, got error: \(error)")
        identifyExpectation.fulfill()
    }

    func profileOk(_ result: OptableTargeting) {
        XCTAssert(result.targetingData.keys.isEmpty == false)
        profileExpectation.fulfill()
    }

    func profileErr(_ error: NSError) {
        XCTFail("Expected success, got error: \(error)")
        profileExpectation.fulfill()
    }

    func targetingOk(_ result: OptableTargeting) {
        XCTAssert(result.targetingData.keys.isEmpty == false)
        targetExpectation.fulfill()
    }

    func targetingErr(_ error: NSError) {
        XCTFail("Expected success, got error: \(error)")
        targetExpectation.fulfill()
    }

    func witnessOk(_ result: HTTPURLResponse) {
        XCTAssert(result.allHeaderFields.keys.contains("x-optable-visitor"))
        XCTAssert(result.statusCode == 200)
        witnessExpectation.fulfill()
    }

    func witnessErr(_ error: NSError) {
        XCTFail("Expected success, got error: \(error)")
        witnessExpectation.fulfill()
    }
}
