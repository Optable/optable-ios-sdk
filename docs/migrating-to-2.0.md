## Migrating to 2.0

This guide lists the changes to make when upgrading an app from 1.x to 2.0 of the SDK.

### Install with Swift Package Manager

Version 1.4.0 is the last version published to CocoaPods. 2.0 and later are available through Swift Package Manager only.

1. Remove `pod 'OptableSDK'` from your `Podfile` and run `pod install`.
2. Add the package in Xcode (File > Add Package Dependencies), or to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/Optable/optable-ios-sdk", from: "2.0.0")
]
```

### Objective-C

#### Import the module

The `OptableSDKIdentifier.h` header no longer exists, so `#import <OptableSDK/OptableSDKIdentifier.h>` no longer compiles. Import the module instead:

```objective-c
@import OptableSDK;
```

#### Profile

`profileWithTraits:id:neighbors:error:` is now `profileWithTraits:identifier:neighbors:error:`, and `identifier` and `neighbors` take `OptableSDKIdentifier` values instead of strings. Before:

```objective-c
[OPTABLE profileWithTraits: @{ @"hasAccount": @YES }
                        id: @"c:12"
                 neighbors: @[@"c:id1"]
                     error: &error];
```

After:

```objective-c
[OPTABLE profileWithTraits: @{ @"hasAccount": @YES }
                identifier: [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_Custom value:@"12"]
                 neighbors: @[[OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_Custom value:@"id1"]]
                     error: &error];
```

A string you already have in `"type:value"` form can be passed with `[OptableSDKIdentifier identifierWithString:@"c:12"]`. Calls that passed `nil` also need the new `identifier:` name. A new `profileWithTraits:identifier:neighbors:hids:error:` also takes hint identifiers, as in `targetingWithIds:hids:error:`.

#### Already-hashed raw values

`identifierWithRawType:value:` and `initWithTypeRawValue:value:` with an `e` or `p` type now send a value that is already a SHA-256 digest as given, instead of hashing it a second time. This matches what `identifierWithString:` already did. A plain-text value is still hashed.

### Swift

#### Profile

`profile(traits:id:neighbors:)` takes `OptableIdentifier` values instead of strings, and a new `hids` parameter. Before:

```swift
try OPTABLE!.profile(traits: ["hasAccount": true], id: "c:12", neighbors: ["c:id1"]) { result in
    // ...
}
```

After:

```swift
try OPTABLE!.profile(traits: ["hasAccount": true], id: .custom(nil, "12"), neighbors: [.custom(nil, "id1")]) { result in
    // ...
}
```

A string you already have in `"type:value"` form can be passed with `.raw("c:12")`.

#### Switch statements over OptableIdentifier

`OptableIdentifier` has a new `.raw` case for pre-encoded identifiers. A `switch` over `OptableIdentifier` without a `default` no longer compiles until it handles `.raw`.

### Profile behavior

These apply to both Swift and Objective-C:

- `id`, `neighbors` and `hids` are encoded like `identify`, so Email addresses and phone numbers are hashed before they leave the device. Before 2.0 they were sent as given.
- The device IDFA is added to `neighbors` and `hids` under the same rules as `targeting`, unless `skipAdvertisingIdDetection` is set.
- At most 64 neighbors are sent; the rest are dropped.
- An `id` that is dropped when encoded, for example a `.hem` that isn't a SHA-256 digest, makes the call fail without sending it, instead of attaching the traits to the device's passport.
- The request carries the same resolver-specific parameters as `targeting`, and the ID5 signature from the response is cached.

See the Profile API sections of the [Swift](usage-swift.md#profile-api) and [Objective-C](usage-objc.md#profile-api) guides for details.
