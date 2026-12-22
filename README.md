# Optable iOS SDK [![iOS SDK CI](https://github.com/Optable/optable-ios-sdk/actions/workflows/ios-sdk-ci.yml/badge.svg)](https://github.com/Optable/optable-ios-sdk/actions/workflows/ios-sdk-ci.yml)

SDK for integrating with an [Optable Data Connectivity Node (DCN)](https://docs.optable.co) from an iOS application.

## Requirements

- iOS 15.0 or later
- Xcode 16 or later (the SDK is built in Swift 6 language mode)

## Install

### Swift Package Manager (SPM)

The [Swift Package Manager](https://www.swift.org/package-manager/) is a tool for automating the distribution of Swift code and is integrated into the swift compiler.

Once you have your Swift package set up, you can add this SDK as a dependency. Add it to the dependencies value of your Package.swift or the Package list in Xcode.

```swift
dependencies: [
    .package(url: "https://github.com/Optable/optable-ios-sdk", from: "2.0.0")
]
```

### CocoaPods

Version 1.4.0 is the last version of the SDK published to [CocoaPods](https://cocoapods.org/), whose trunk became read-only on December 2, 2026. Later versions are available through Swift Package Manager only.

To upgrade an app from 1.x, see the [migration guide](docs/migrating-to-2.0.md).

## Usage

Simplest usage example:

```swift
// Configure
let config = OptableConfig(tenant: "acmeco", originSlug: "my-app", host: "na.edge.optable.co")
let optableSDK = OptableSDK(config: config) // can instantiate multiple instances

// Use
let ids: [OptableIdentifier] = [
    .emailAddress("test@test.test"),
    .phoneNumber("+1234567890")
]
try await optableSDK.identify(ids)
```

`tenant` is your Optable tenant name, `originSlug` is the slug of your SDK source, and `host` is the regional service domain enabled for your account (`na.edge.optable.co`, `au.edge.optable.co` or `eu.edge.optable.co`). See the integration guides for details.

For more detailed usage guide, see our:

- [<ins>Swift integration guide</ins>](docs/usage-swift.md)
- [<ins>Objective-C integration guide</ins>](docs/usage-objc.md)

## Demo Applications

The Swift and Objective-C demo applications show a working example of `identify` , `targeting`, `profile` and `witness` APIs, as well as integrations with the [Google Ad Manager 360](https://admanager.google.com/home/) ad server and [Prebid Mobile](https://docs.prebid.org/prebid-mobile/prebid-mobile.html), enabling the targeting of ads to audiences activated in the [Optable](https://optable.co/) DCN.

By default, the demo applications will connect to the [Optable](https://optable.co/) demo DCN.

The demo apps depend on the [GAM Mobile Ads SDK for iOS](https://developers.google.com/ad-manager/mobile-ads-sdk/ios/quick-start) and the [Prebid Mobile SDK for iOS](https://docs.prebid.org/prebid-mobile/pbm-api/ios/code-integration-ios.html), and load ads from a GAM360 account operated by [Optable](https://optable.co/).

**Build**

`demo-ios-swift` uses Swift Package Manager: open `demo-ios-swift/demo-ios-swift.xcodeproj` in [Xcode](https://developer.apple.com/xcode/), which fetches the dependencies, and build and run from there.

[Cocoapods](https://cocoapods.org/) is required to build `demo-ios-objc`. After cloning the repo, `cd` into its directory and run:

```bash
cd demo-ios-objc

# Install dependencies
pod install
```

Then open the generated `demo-ios-objc.xcworkspace` in [Xcode](https://developer.apple.com/xcode/), and build and run from there.

## Pull Request Titles

PR titles follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) with an optional scope, and a `!` after the type or scope for a breaking change:

```
type(scope): summary
```

Examples:

```
fix: send gdpr without a consent string
fix(objc): don't hash a raw e/p SHA-256 twice when it has whitespace
chore: build the Objective-C demo with SPM and drop CocoaPods
feat!: add OptableIdentifier.raw for pre-encoded identifiers
```

Types, closed list: `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `ci`, `chore`.

- Start the summary lowercase, in the imperative mood (`add`, not `adds` or `added`), with no trailing period.
- Keep the whole title under 72 characters.
- The scope is optional. Add it when it helps place the change, in one short lowercase word.
- For a breaking change, add the `!` and tick "Breaking change" in the PR description.
- Dependabot PRs keep the title Dependabot gives them.
