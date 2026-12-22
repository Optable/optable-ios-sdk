<!-- Title: `type(scope): summary` (conventional commits), scope optional, `!` after the type or scope for a breaking change. ex: `fix(objc): don't hash a raw e/p SHA-256 twice when it has whitespace`, `feat!: add OptableIdentifier.raw for pre-encoded identifiers`. Types: feat|fix|perf|refactor|test|docs|ci|chore -->
## Why

<!-- What problem does this solve? Link Slack/Sentry/issue if relevant -->

## What Changed

<!-- Bullet points: [component]: change + reason if non-obvious.
     Components: Source, demo-ios-swift, demo-ios-objc, CI -->

## How to Test

<!-- How to QA/Test this PR -->

- [ ] `bundle exec fastlane tests` passes
- [ ] Verified in demo-ios-swift / demo-ios-objc
- [ ] README updated (if public API changed)

<!-- Screenshot or recording from a demo app if behavior is visible -->

## Notes

<!-- Tradeoffs, edge cases, migration steps, follow-ups -->

- [ ] Breaking change
- [ ] Requires release <!-- a bare X.Y.Z release tag (e.g. 2.0.0) should be published after merge -->
