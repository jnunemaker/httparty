# httparty

## Development

- `bundle install`, then `bundle exec rake` runs the RSpec suite (`spec/`) and the Cucumber features (`features/`). Both must pass.
- New behavior needs tests.
- Supports Ruby >= 2.7 (`required_ruby_version` in `httparty.gemspec`); CI runs a matrix of versions, so avoid newer-only syntax.
- Don't change `lib/httparty/version.rb` except when preparing a release.

## Releasing

1. Bump `lib/httparty/version.rb` and merge to `main`.
2. Fetch `main` and get the release commit SHA.

   ```sh
   git fetch origin main && git rev-parse refs/remotes/origin/main
   ```

3. Replace `COMMIT_SHA` with that SHA. Read the version from the same commit.

   ```sh
   git show COMMIT_SHA:lib/httparty/version.rb
   ```

4. Replace `vX.Y.Z` with the version shown. Create the tag on `COMMIT_SHA` and push it only if tag creation succeeds.

   ```sh
   git tag vX.Y.Z COMMIT_SHA && git push origin refs/tags/vX.Y.Z
   ```

5. The tag triggers the [release workflow](.github/workflows/release.yml). It builds the gem, verifies that the version matches the tag, publishes to RubyGems via Trusted Publishing, and creates the GitHub Release with generated notes. Check it with `gh run list --workflow release.yml`.

`Changelog.md` points to GitHub Releases for everything since 0.22; don't add entries to it.
