# Changelog

## 0.4.1

- `NeProvider` now absorbs every cookie from comma-joined `Set-Cookie`
  response headers. The old `_splitSetCookie` tracked `;` depth without ever
  decrementing it, so only the first cookie (`MUSIC_A_T`) was stored; every
  subsequent EAPI request was missing `MUSIC_A`, `__csrf` and `NMTID`, and
  NetEase search replied `code=400` (`搜索结果空，请稍后重试`), making NE
  candidates disappear entirely. Commas inside `Expires=Wed, 05 Jan ...` are
  no longer treated as cookie separators.

## 0.4.0

- `des_ede.dart` is now a faithful pure-Dart port of LDDC's
  `tripledes.py` instead of delegating to pointycastle's `DESedeEngine`. QQ
  Music's cloud QRC ciphertext uses a DES-EDE-EDE variant that differs from
  standard FIPS 3DES, so the old implementation produced garbage plaintext.
  Added `tripledesEcbEncrypt` (for round-trip tests/tooling) and regression
  coverage against a real captured QQ ciphertext block.
- `QmProvider.search` now uses `DoSearchForQQMusicDesktop` for song and album
  queries (`DoSearchForQQMusicLite` responses started coming back with
  `code=2001` and an empty body). Response parsing accepts both `body.song.list`
  and `body.item_song`, `name` as a fallback for `title`, and `meta` either at
  the top level or nested under `body`. `getLyrics` no longer requires a
  non-null album name — an empty album is base64-encoded as before.
- `PackageHttpClient` stores `Set-Cookie` values per host instead of in a
  provider-shared jar. An explicit `cookie` header on a request is preserved
  and is not overwritten by the shared or per-host cookie jar.
- `LyricFinder.fetchLyrics` tries the provider matching the song's source
  first, and skips providers that return lyrics without an `orig` track.
- Updated NetEase fixtures and QQ provider tests for the new request/response
  shapes; 145 tests passing (1 skipped), `dart analyze` clean.

## 0.3.1

- Plain line-by-line LRC no longer gets a fabricated `end` equal to the next
  line's `start`. `parseLrc` only fills timestamps the input actually carries,
  so ordinary LRC lines keep `end == null` (also for multi-stamp NetEase-style
  lines). Consumers can now tell a held line from an instrumental interlude
  instead of every interlude being swallowed by a stretched line. This
  intentionally diverges from LDDC's previous-line fill.
- Explicit end markers are now honoured: a trailing `<mm:ss.xx>` on enhanced
  LRC and a trailing `[mm:ss.xx]` on verbatim LRC set the line (and last word)
  end instead of being dropped.
- `Lyrics.toFullTimestamp` gains `maxLineDurationMs` (defaults to
  `Lyrics.defaultMaxLineDurationMs`, 8 s). A line whose end is unknown is
  capped instead of being stretched onto the next line, so instrumental gaps
  stay blank after conversion (e.g. in SRT output); pass `null` to restore the
  old stretch-to-next behaviour. Explicitly known ends are untouched, and the
  final line still runs to the track duration (or to the bound when the
  duration is unknown) — only gaps *between* lines are treated as interludes.
- Tests: regression coverage for plain-LRC interludes, explicit enhanced /
  verbatim end markers, capped full-timestamp conversion, and the legacy
  opt-out.

## 0.3.0

- New providers: `QmProvider` (QQ Music `musicu.fcg` envelope with cloud-QRC
  decrypt via 3DES-EDE-EDE + zlib) and `NeProvider` (NetEase Cloud Music EAPI
  envelope with anonymous auto-login and lazy session bootstrap).
- New `NeCookieStore` interface + `InMemoryNeCookieStore` default for persisting
  anonymous-login cookies (default TTL = 10 days, matching upstream).
- `package:archive` added; `KRC` and `QRC` decryption paths migrated from
  `dart:io` zlib to a pure-Dart `ZLibDecoder` for cross-platform support.
- YRC parser preserved per upstream LDDC; multi-stamp LRC parser now produces
  one line per timestamp to match `LDDC\core\parser\lrc.py` behaviour.
- Fixed `QmProvider._ensureComm` recursion (the inner `GetSession` call now
  passes `needsSession: false` so `_request` doesn't loop forever waiting on
  the same comm block).
- 80 tests passing; `dart analyze` clean; default `LyricFinder` chain now
  includes QQ and NetEase.

## 0.2.0

- Add Kugou (`KgProvider`) — full search + album + playlist + KRC lyrics
  decryption via `LDDC\core\decryptor\__init__.py` parity (XOR + zlib) with
  the canonical `LnT6xpN3khm36zse0QzvmgTZ3waWdRSA` signature.
- New crypto layer (`lib/src/crypto/`):
  - `aes_ecb.dart` — AES-128-ECB with PKCS#7 padding (NIST vector verified).
  - `des_ede.dart` — 3DES (DES-EDE-EDE) for QQ cloud QRC decryption.
  - `qmc1.dart` — QMC1 XOR stream cipher for local QRC files.
  - `qrc.dart` — orchestrator for QRC decrypt (`QrcType.local` / `QrcType.cloud`).
  - `krc.dart` — KRC decryption (magic-check + XOR + zlib).
  - `eapi.dart` — NetEase EAPI AES-128-ECB envelope (request sign, response
    decrypt, anonymous-username derivation, cache-key helper).
  - `kugou_sign.dart` — Kugou signature + header helpers.
- New parsers (`lib/src/parser/`):
  - `qrc.dart` — QRC XML parser (per-word timings, interlude markers).
  - `krc.dart` — KRC plaintext parser with `[language]` romaji/translation
    lane handling.
  - `yrc.dart` — NetEase YRC word-timed parser.
- Expand `LyricsHttpClient` with a `send(LyricsHttpRequest)` API plus
  `LyricsHttpRequest` envelope (forward-compatible with HTTP/2 transports).
- `LyricsProvider` gains a nullable `searchSongList(SearchQuery)` hook so the
  album/playlist path is opt-in.
- `LyricFinder` adds a TTL-cached `searchSongs` and a `fetchLyrics(song)`
  waterfall that walks providers in priority order.
- New exceptions: `LyricsDecryptError`, `LyricsSignError`,
  `LyricsRateLimitedException`.
- Tests: crypto primitives, QRC/KRC/YRC parsers, Kugou provider stub,
  HTTP client envelope. 59 tests pass; `dart analyze` is clean.

## 0.1.0

- Initial scaffold.
- Core data models: `Source`, `SearchType`, `LyricsFormat`, `Language`,
  `LyricsType`, `SongInfo`, `SongListInfo`, `LyricInfo`, `SearchInfo`,
  `Artist`, `LyricsWord`, `LyricsLine`, `LyricsData`, `FSLyrics*`, `Lyrics`,
  `FSLyrics`, `APIResultList`.
- `LyricsHttpClient` abstraction with `package:http` implementation.
- `LyricsProvider` interface (search / getLyricsList / getLyrics).
- LRCLIB provider as the first concrete reference implementation.
- GPL-3.0-only license inherited from upstream LDDC.
