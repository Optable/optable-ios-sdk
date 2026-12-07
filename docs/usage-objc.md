## Usage (Objective-C)

Configuring an instance of the `OptableSDK` from an Objective-C application is similar to the above Swift example, except that the caller should set up an `OptableDelegate` protocol delegate. The first step is to implement the delegate itself, for example, in an `OptableSDKDelegate.h`:

```objective-c
@import OptableSDK;

@interface OptableSDKDelegate: NSObject <OptableDelegate>
@end
```

And in the accompanying `OptableSDKDelegate.m` follows a simple implementation of the delegate calling `NSLog()`:

```objective-c
#import "OptableSDKDelegate.h"
@import OptableSDK;

@interface OptableSDKDelegate ()
@end

@implementation OptableSDKDelegate
- (void)identifyOk:(NSHTTPURLResponse *)result {
    NSLog(@"Success on identify API call. HTTP Status Code: %ld", result.statusCode);
}
- (void)identifyErr:(NSError *)error {
    NSLog(@"Error on identify API call: %@", [error localizedDescription]);
}
- (void)profileOk:(OptableTargeting *)result {
    NSLog(@"Success on profile API call: %@", result.targetingData);
}
- (void)profileErr:(NSError *)error {
    NSLog(@"Error on profile API call: %@", [error localizedDescription]);
}
- (void)targetingOk:(OptableTargeting *)result {
    NSLog(@"Success on targeting API call: %@", result.targetingData);
}
- (void)targetingErr:(NSError *)error {
    NSLog(@"Error on targeting API call: %@", [error localizedDescription]);
}
- (void)witnessOk:(NSHTTPURLResponse *)result {
    NSLog(@"Success on witness API call. HTTP Status Code: %ld", result.statusCode);
}
- (void)witnessErr:(NSError *)error {
    NSLog(@"Error on witness API call: %@", [error localizedDescription]);
}
@end
```

You can then create an instance of the SDK with an `OptableConfig` for your tenant and SDK source from your main `AppDelegate.m`, and point it to your delegate implementation as in the following example:

```objective-c
#import "OptableSDKDelegate.h"
@import OptableSDK;

OptableSDK *OPTABLE = nil;
...
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    ...

    OptableSDKDelegate *delegate = [OptableSDKDelegate new];

    OptableConfig *config = [[OptableConfig alloc] initWithTenant: @"acmeco" originSlug: @"my-app"];
    config.host = @"na.edge.optable.co";

    OPTABLE = [[OptableSDK alloc] initWithConfig: config];
    OPTABLE.delegate = delegate;

    ...
}
@end
```

`tenant` is your Optable tenant name (here `acmeco`), sent as the `t` query parameter, and `originSlug` is the slug of your SDK source (here `my-app`), sent as `o`. `host` is the regional service domain enabled for your account: `na.edge.optable.co` (North America, the default), `au.edge.optable.co` (Australia / New Zealand) or `eu.edge.optable.co` (Europe). Contact your account representative if you're unsure which regions you have.

You can call various SDK APIs on the instance as shown in the examples below. It's also possible to configure multiple instances of `OptableSDK` in order to connect to other (e.g., partner) DCNs and/or reference other configured application slug IDs. Note that the `insecure` flag should always be set to `NO` unless you are testing a local instance of the DCN yourself.

You can disable user agent `WKWebView` based auto-detection and provide your own value by setting the `customUserAgent` parameter to a string value, similar to the Swift example.

By default the SDK does not send an `Origin` HTTP header. If your DCN expects one, you can set the optional `origin` parameter to the origin you want your mobile traffic attributed to, and its value will be sent as the `Origin` header on every Optable API request (`identify`, `targeting`, `profile`, `witness`):

```objective-c
config.origin = @"https://www.acmeco.com";
```

### Configuration options

Besides `tenant`, `originSlug` and `host`, `OptableConfig` has the following optional properties. All of them can be set after the config is created.

| Property | Default | Description |
|---|---|---|
| `path` | `@"v2"` | The API path, used to build request URLs such as `https://na.edge.optable.co/v2/identify`. You should not normally need to change it. |
| `insecure` | `NO` | Use HTTP instead of HTTPS. Only for testing against a local DCN. |
| `apiKey` | `nil` | A Service Account API key, sent as an `Authorization: Bearer` header. Required when the API endpoint is configured as private. |
| `customUserAgent` | `nil` | A `User-Agent` to send instead of the one detected from `WKWebView`. |
| `origin` | `nil` | A value sent as the `Origin` HTTP header. |
| `skipAdvertisingIdDetection` | `NO` | When `YES`, the SDK never adds the device IDFA to `identify`, `targeting` and `profile` requests. |
| `cacheTTL` | 24 hours | How long, in seconds, cached targeting data stays valid. |

#### Privacy and consent

The SDK forwards consent signals with every request. You can set them explicitly as properties on `OptableConfig`:

```objective-c
config.reg = @"gdpr";                 // privacy regulation override: "gdpr", "can" or "us"
config.gdpr = @1;                     // whether GDPR applies: 1 or 0
config.gdprConsent = @"<TCF string>"; // TCF EU v2 consent string
config.gpp = @"<GPP string>";         // GPP consent string
config.gppSid = @"2,7";               // GPP section IDs that apply, required when gpp is set
```

If you don't set them, the SDK reads the values that an IAB-compliant consent management platform (CMP) stores in `NSUserDefaults`:

| Config property | `NSUserDefaults` fallback key | Sent as |
|---|---|---|
| `gdpr` + `gdprConsent` | `IABTCF_gdprApplies` + `IABTCF_TCString` | `gdpr`, `gdpr_consent` |
| `gpp` | `IABGPP_HDR_GppString` | `gpp` |
| `gppSid` | `IABGPP_GppSID` | `gpp_sid` |
| `reg` | none | `reg` |

`gdpr` and `gdprConsent` are used together: if either one is missing from the config, the SDK ignores both and uses the `NSUserDefaults` values instead. `gppSid` falls back to `IABGPP_GppSID` only when `gpp` comes from `NSUserDefaults` `IABGPP_HDR_GppString` (not the legacy `IABGPP_2_TCString`), so the section IDs always match the string they describe: if you set `gpp` in the config, set `gppSid` too. The CMP stores section IDs separated by underscores (`2_7`); the SDK sends them comma-separated (`2,7`).

If `IABGPP_HDR_GppString` is not set, the SDK also reads `gpp` from `IABGPP_2_TCString`, a key that earlier versions of the SDK used. Empty or whitespace-only values count as not set.

### Identify API

To associate a user device with an authenticated identifier such as an Email address, or with other known IDs such as the Apple ID for Advertising (IDFA), or even your own vendor or app level `PPID`, you can call the `identify` API as follows:

```objective-c
@import OptableSDK;
...
NSError *error = nil;
NSArray *ids = @[
    [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_EmailAddress value:@"test@test.test"],
    [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_PhoneNumber value:@"+1234567890"],
];

[OPTABLE identify: ids error: &error];
```

Note that `error` will be set only in case of an internal SDK exception. Otherwise, any configured delegate `identifyOk` or `identifyErr` will be invoked to signal success or failure, respectively.

The SDK automatically adds the Apple ID for Advertising (IDFA) to the identifiers sent by `identify`, `targeting` and `profile` whenever the user has authorized tracking. You don't need to pass it yourself. To turn this off, set `skipAdvertisingIdDetection` to `YES` on your `OptableConfig`.

> :warning: **IDFA requires user authorization**: Apple requires permission to use IDFA via the [AppTrackingTransparency](https://developer.apple.com/app-store/user-privacy-and-data-use/) framework. The SDK only reads the current authorization status and **does not** show the ATT prompt itself. Your application must request authorization, for example with `[ATTrackingManager requestTrackingAuthorizationWithCompletionHandler:]`, and must set the _Privacy - Tracking Usage Description_ (`NSUserTrackingUsageDescription`) string in its `Info.plist`. Until the user authorizes tracking, no IDFA is sent.

#### Normalization before hashing

The SDK computes the SHA-256 hash of email addresses and phone numbers on the device, so they are **not** sent in plain text.

Before hashing, the SDK removes all whitespace and lowercases the value. It does **not** otherwise reformat it. In particular, phone numbers are not converted to [E.164](https://en.wikipedia.org/wiki/E.164), so `@"+1 555-123-4567"`, `@"+15551234567"` and `@"5551234567"` produce three different hashes. Pass phone numbers in E.164 format (for example, `@"+15551234567"`) so that they match the identifiers in your DCN.

#### Already-hashed identifiers

If you already have the SHA-256 hash of an email address or phone number, for example from your backend, pass it with the `OptableSDKIdentifierType_HEM` or `OptableSDKIdentifierType_HashedPhoneNumber` type so that the SDK doesn't hash it a second time:

```objective-c
NSArray *ids = @[
    [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_HEM value:@"<sha256 of the normalized email address>"],
    [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_HashedPhoneNumber value:@"<sha256 of the E.164 phone number>"],
];

[OPTABLE identify: ids error: &error];
```

The value must be a 64-character hexadecimal SHA-256 digest, computed with the same normalization the SDK uses (whitespace removed, lowercased). The SDK lowercases the digest but does not hash it again. Values that aren't a valid SHA-256 digest are dropped and not sent, so a plain-text email address or phone number passed by mistake never leaves the device.

Do not pass a hash with the `OptableSDKIdentifierType_EmailAddress` or `OptableSDKIdentifierType_PhoneNumber` types: those types always hash their value, so the DCN would receive a hash of the hash. Already-hashed identifiers work the same way with `targeting`.

### Profile API

To associate key value traits with the device, for eventual audience assembly, you can call the profile API as follows:

```objective-c
@import OptableSDK;
...
NSError *error = nil;
[OPTABLE profileWithTraits: @{ @"gender": @"F", @"age": @38, @"hasAccount": @YES }
                identifier: nil
                 neighbors: nil
                     error: &error];
```

On success, the delegate's `profileOk` receives the `OptableTargeting` for the profile, which is also cached for `targetingFromCache`.

You can optionally pass an `identifier` to associate the traits with instead of the device's passport, a list of `neighbors` (related identifiers to link to it), and hint identifiers (`hids`), as in `targeting`. They are `OptableSDKIdentifier` values, encoded the same way as for `identify`, so Email addresses and phone numbers are hashed before they leave the device:

```objective-c
[OPTABLE profileWithTraits: @{ @"hasAccount": @YES }
                identifier: [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_Custom value:@"user-1234"]
                 neighbors: @[
                     [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_EmailAddress value:@"some.email@address.com"]
                 ]
                      hids: nil
                     error: &error];
```

On the DCN, `profile` works like an `identify` call followed by a `targeting` call: the `neighbors` are linked to the profile, then targeting is resolved for the `identifier`, or for the device's passport when no `identifier` is given. The request carries the same [resolver-specific parameters](#resolver-specific-parameters) as `targeting`, and the device IDFA is added to both `neighbors` and `hids` under the same rules.

- If the `identifier` is dropped when encoded, for example an `OptableSDKIdentifierType_HEM` identifier that isn't a SHA-256 digest, `profile` returns `NO` with an error without sending the request, so the traits are never attached to the passport instead. The error names the identifier type, not its value.
- The DCN rejects a whole call that has more than 64 neighbors, so the SDK sends at most `OptableSDK.maxProfileNeighbors` (64), the IDFA first, and drops the rest. Neighbors and `hids` that are dropped when encoded are left out, as with `identify`.

### Targeting API

To get the targeting key values associated by the configured DCN with the device in real-time, you can call the `targeting` API and expect that on success, the resulting keyvalues to be used for targeting will be sent in the `targetingOk` message to your delegate (see the example delegate implementation above):

```objective-c
@import OptableSDK;
...
NSError *error = nil;
[OPTABLE targeting: @[
    [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_EmailAddress value:@"test@test.test"]
]
             error: &error];
```

You may optionally supply hint identifiers (`hids`) which are forwarded as resolver-specific `hid` parameters, used by integrations such as ID5 Mobile In-App:

```objective-c
[OPTABLE targetingWithIds: @[
    [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_EmailAddress value:@"test@test.test"]
]
                     hids: @[
    [OptableSDKIdentifier identifierWithType:OptableSDKIdentifierType_PhoneNumber value:@"+1234567890"]
]
                    error: &error];
```

> :information_source: For more details on `hid` parameters, including the supported identifier types, check:
> [Optable Real-Time API Integrations Guide > Resolver Specific Parameters > ID5 Mobile In-App](https://docs.optable.co/optable-documentation/guides/real-time-api-integrations-guide/resolver-specific-parameters#id5-mobile-in-app)

#### Resolver-Specific Parameters

On every targeting and profile call the SDK automatically attaches the parameters required by resolver-specific integrations such as ID5 Mobile In-App:

- `bundle`: the application's bundle identifier.
- `ver`: the application's version (`CFBundleShortVersionString`).
- `ua`: the user agent of the device's default browser, detected asynchronously via `WKWebView` at SDK initialization. If a targeting call happens before detection completes, the parameter is omitted; set the `customUserAgent` configuration parameter to guarantee it is always present.
- `id5_signature`: the ID5 signature cached from a previous targeting or profile response, when available.

When a targeting or profile response contains an ID5 EID, the SDK extracts the associated signature and caches it in client storage. The cached signature persists across app restarts, is sent as `id5_signature` on subsequent targeting and profile calls to improve ID5 resolve rates, and is removed by `targetingClearCache`. A targeting or profile response that contains no ID5 signature removes any previously cached one, so the SDK never sends a stale signature.

In addition, unless `skipAdvertisingIdDetection` is set in the configuration, the device IDFA is automatically added to both `ids` and `hids` when ad tracking is authorized by the user.

#### Caching Targeting Data

The targeting and profile methods automatically cache the resulting `OptableTargeting` in client storage on success, so `targetingFromCache` returns the result of whichever of the two calls completed last. You can subsequently retrieve the cached key value data as follows:

```objective-c
@import OptableSDK;
...
OptableTargeting *cachedOptableTargeting = [OPTABLE targetingFromCache];
if (cachedOptableTargeting != nil) {
  // cachedOptableTargeting is an OptableTargeting, the same type passed to targetingOk
}
```

You can also clear the locally cached targeting data:

```objective-c
@import OptableSDK;
...
[OPTABLE targetingClearCache];
```

Note that both `targetingFromCache` and `targetingClearCache` are synchronous.

##### Cache Expiry

Cached targeting data expires 24 hours after it was fetched. Once an entry has expired, `targetingFromCache` reports it as absent by returning `nil`, and clears it from client storage. Call the targeting API again to refresh it.

You can change the lifetime by setting the `cacheTTL` property, expressed in seconds:

```objective-c
@import OptableSDK;
...
config.cacheTTL = 60 * 60; // expire cached targeting data after one hour
```

The default is `OptableConfig.defaultCacheTTL`, which is 24 hours. Setting `cacheTTL` to `0` effectively disables the cache, since every entry is then already expired by the time it is read.

#### The OptableTargeting result

`targeting`, `profile` and `targetingFromCache` all return an `OptableTargeting` object with three properties:

| Property | Type | Description |
|---|---|---|
| `targetingData` | `NSDictionary *` | The full targeting response from the DCN. |
| `gamTargetingKeywords` | `NSDictionary *` (nullable) | Key-values ready to use as Google Ad Manager custom targeting. For each audience in the response, the key is the audience's `keyspace` and the value is its audience IDs, joined with commas. `nil` when the response has no `audience` field, and empty when it has no audiences with a `keyspace`. |
| `ortb2` | `NSString *` (nullable) | The response's `ortb2` object as a JSON string, ready to pass to Prebid Mobile. `nil` when the response contains no `ortb2` object. |

### Passport and visitor ID

The DCN returns a _passport_ (a signed JWT) that the SDK stores and sends back on every call. It encodes the _visitor ID_ the DCN uses to identify the device. Both can be read from the SDK:

```objective-c
NSString *passport = [OPTABLE passport];   // nullable, the raw JWT
NSString *visitorId = [OPTABLE visitorId]; // nullable, the passport's `id` claim
```

Both return `nil` until a call to the DCN has returned a passport. They are stored per host, tenant and source.

### Witness API

To send real-time event data from the user's device to the DCN for eventual audience assembly, you can call the witness API as follows:

```objective-c
@import OptableSDK;
...
NSError *error = nil;
[OPTABLE witnessWithEvent: @"GAMBannerViewController.loadBannerClicked"
               properties: @{ @"example": @"value" }
                    error: &error];
```

### Integrating GAM360

We can further extend the above `targetingOk` example delegate implementation to show an integration with a [Google Ad Manager 360](https://admanager.google.com/home/) ad server account, which uses the [Google Mobile Ads SDK's targeting capability](https://developers.google.com/ad-manager/mobile-ads-sdk/ios/targeting).

We also extend the `targetingErr` delegate handler to load a GAM ad without targeting data in case of `targeting` API failure.

```objective-c
@implementation OptableSDKDelegate
  ...
- (void)targetingOk:(OptableTargeting *)result {
    // Update the GAM banner view with result targeting keyvalues:
    GAMRequest *request = [GAMRequest request];
    request.customTargeting = result.gamTargetingKeywords;
    [self.bannerView loadRequest:request];
}
- (void)targetingErr:(NSError *)error {
    // Load GAM banner even in case of targeting API error:
    GAMRequest *request = [GAMRequest request];
    [self.bannerView loadRequest:request];
}
  ...
@end
```

It's assumed in the above code snippet that `self.bannerView` is a pointer to a `GAMBannerView` instance which resides in your delegate and which has already been initialized and configured by a view controller. Delegate methods are always called on the main thread, so the ad can be loaded directly from them.

### Integrating Prebid Mobile

If you use [Prebid Mobile](https://docs.prebid.org/prebid-mobile/prebid-mobile.html), pass the `ortb2` string from the `OptableTargeting` result to Prebid as its global ORTB config, so that Optable data is included in bid requests. You can also add `gamTargetingKeywords` to the Google Ad Manager request that Prebid adds its bids to. If targeting fails, or the result has no `ortb2`, clear the global ORTB config so that stale data isn't sent.

```objective-c
@import GoogleMobileAds;
@import PrebidMobile;
...

// In the class that owns bannerAdUnit (a Prebid BannerAdUnit) and bannerView (a GAMBannerView),
// both already initialized:
- (void)loadPrebidAdWithTargetingData:(OptableTargeting * _Nullable)optableTargeting {
    // Pass Optable data to Prebid, or clear it when there is none:
    [Targeting.shared setGlobalORTBConfig:optableTargeting.ortb2];

    GAMRequest *adRequest = [GAMRequest request];
    adRequest.customTargeting = optableTargeting.gamTargetingKeywords;

    __weak typeof(self) weakSelf = self;
    [self.bannerAdUnit fetchDemandWithAdObject:adRequest completion:^(enum ResultCode result) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf.bannerView loadRequest:adRequest];
        });
    }];
}
```

Call `loadPrebidAdWithTargetingData:` from your delegate's `targetingOk:` with the result, and from `targetingErr:` with `nil`. Delegate methods are always called on the main thread.

A working example is available in the demo application (`OptableSDKDelegate.m`).

### Identifying visitors arriving from Email newsletters

If you send Email newsletters that contain links to your application (e.g., universal links), then you may want to automatically _identify_ visitors that have clicked on any such links via their Email address.

- [Check our url identify guide](identify-from-url.md)
