# Debug signing key

`debug.keystore` is the shared key for test builds (password `android`, the Android default). It is public on purpose: keeping one key lets each new test APK install over the last one without losing progress.

Never use it for the Play Store. The release key must be made privately and must never be committed.
