# Libreezy

Libreezy is a **multiplatform Swift library + reference app** for **no-copy (or minimal-copy) access** to a user’s photos and videos from the native **Apple Photos** library, with first-class support for **Limited Photos Library** permissions.

- **LibLibreezy**: reusable library for third-party apps
- **Libreezy**: demo app that showcases recommended UX + integration patterns

> Goal: make it *easy and correct* for apps to access large photos/videos (including across multiple sessions) **without “importing/copying” the user’s camera roll**, while respecting user privacy and Apple’s Photos permission model.

---

## Why this exists

Apple’s Photos stack is powerful, but there are sharp edges:

- Users often prefer **Limited Access** (select specific items), not “entire camera roll.”
- Apps need to work across sessions where the set of allowed items may change.
- Large videos are expensive to copy and slow to duplicate.
- Access methods vary by:
  - photo vs video
  - local vs iCloud-only items
  - network availability
  - background/foreground execution
  - export needs vs streaming needs

Libreezy provides a cohesive abstraction around:
- permission flows (including Limited Library changes)
- stable asset references
- read access patterns that **avoid unnecessary local copies**
- “best effort” no-copy semantics with clear fallback options when the OS requires a temporary file

---

## Non-goals

- Replacing PhotoKit entirely
- Offering DRM bypass or restricted content extraction
- Guaranteeing *zero* disk writes in all cases (Apple sometimes requires a temporary file for certain exports; Libreezy makes that explicit and controllable)

---

## Core principles

1. **User privacy first**
   - Default to Limited Library permissions UX
   - Always allow the user to expand or edit selection
2. **No-copy by default**
   - Prefer streaming / file-backed access where possible
   - Avoid duplicating entire libraries into app sandbox
3. **Stable references**
   - Persist safe, stable IDs and re-resolve on launch
4. **Explicit tradeoffs**
   - If a temporary file is required, do it in an explicit, controllable “staging” area with lifecycle rules
5. **Predictable developer experience**
   - A small, well-documented API surface
   - Works on iOS / iPadOS / macOS (and optionally visionOS)

---

## Platform + framework notes

LibLibreezy is built on:
- `Photos` / `PhotoKit` (`PHAsset`, `PHPhotoLibrary`, `PHImageManager`)
- Optional: `AVFoundation` for playback utilities
- Swift Concurrency (`async/await`)
- SwiftUI (demo app)

> “No-copy” in practice generally means:
> - prefer `PHAssetResourceManager` streaming to a consumer
> - or request an `AVAsset` (which may be backed by the Photos library / iCloud)
> - avoid “export to file” unless the client explicitly requests it

---

## High-level architecture

LibLibreezy is split into these modules:

- **Authorization**
  - request/check Photos access
  - handle limited-library UX
  - observe and respond to library changes
- **Asset Index**
  - list and query assets the app can see
  - map from persisted references → live assets
- **Access Providers**
  - unified API to obtain:
    - thumbnails / previews
    - full-resolution images
    - playable video (`AVAsset`)
    - byte streams for video resources (best-effort)
- **Staging (Optional)**
  - controlled temporary file staging for workflows that require file URLs
  - TTL cleanup + size quotas
- **Persistence**
  - store “asset references” in app storage
  - rehydrate across launches

---

## Permission model and the “Limited Library” problem

Apple Photos permissions include:
- `.authorized`
- `.limited`
- `.denied` / `.restricted`
- `.notDetermined`

Key constraints:
- Under `.limited`, the app only sees assets the user selected.
- The user can modify that selection at any time.
- The app must gracefully handle “missing” previously-referenced assets.

Libreezy addresses this with:

### A) A first-class “selection lifecycle”
- On first run, ask for **Limited** access (or guide the user to it)
- Provide an “Add More Photos…” button that uses Apple’s limited-library picker UI
- Provide a “Manage Access…” entry point that opens Apple’s UI

### B) Persistent Asset References
LibLibreezy persists *only* safe identifiers required to re-resolve access:
- `localIdentifier` (string) for `PHAsset`
- optional metadata snapshots (creationDate, mediaType, duration, etc.) for UI stability

On launch, LibLibreezy:
- checks current authorization status
- re-fetches assets by `localIdentifier`
- marks references as:
  - available
  - missing (not permitted anymore / deleted)
  - temporarily unavailable (iCloud-only + offline)

### C) Change observation
- Uses `PHPhotoLibraryChangeObserver` to react to:
  - selection changes in Limited mode
  - deletions or edits
  - iCloud state changes (indirectly observed via request results)

---

## Public API (proposed)

> This is the contract an LLM (or human) should implement. Naming is flexible; semantics are not.

### Types

#### `LibreezyClient`
The main entry point.

Responsibilities:
- authorization
- listing/querying assets
- opening access sessions for reading

#### `LibreezyAuthorizationStatus`
A library-owned status enum mapping Apple’s statuses, with helper booleans:
- `canRead`
- `isLimited`
- `needsUserAction`

#### `LibreezyAssetRef`
A persistable reference to an asset:
- `id: String` (PHAsset localIdentifier)
- `mediaType: LibreezyMediaType` (image/video)
- `creationDate: Date?`
- `duration: TimeInterval?` (video)
- `pixelSize: CGSize?` (optional snapshot)
- `fingerprint: String?` (optional future enhancement)

#### `LibreezyAsset`
A resolved “live” asset wrapper:
- `ref: LibreezyAssetRef`
- internal `phAsset: PHAsset`

#### `LibreezyReadOptions`
Controls tradeoffs:
- `deliveryMode` (fast/highQuality)
- `networkAccessAllowed` (for iCloud)
- `preferNoCopy` (default true)
- `allowStagingToFileURL` (default false)
- `stagingPolicy` (ttl/quota)

#### `LibreezyImageResult`
- `uiImage` / `cgImage` / platform image
- `metadata` (orientation, pixelSize, etc.)

#### `LibreezyVideoAccess`
A “capability object” that may contain:
- `avAsset: AVAsset?` (playback)
- `resourceStream: AsyncThrowingStream<ByteBuffer>` (best-effort)
- `fileURL: URL?` (only if staging allowed and required)
- `contentType: UTType?`
- `estimatedSize: Int64?`

### Authorization

```swift
let client = LibreezyClient()

let status = await client.authorizationStatus()

switch status {
case .notDetermined:
  let newStatus = await client.requestAuthorization(preferLimited: true)
case .limited:
  // show "Add More…" + "Manage Access…" UI
case .authorized:
  // full library access
case .denied, .restricted:
  // explain + link to Settings
}

Limited library picker / manage UI

// Adds more items to the current limited selection.
// On iOS: present the system picker UI.
// On macOS: open the appropriate system UX.
try await client.presentLimitedLibraryPicker(from: somePresentationContext)

// Opens Settings / system manage UI entry point
client.openPhotosPrivacySettings()

Listing assets visible to the app

let assets = try await client.fetchAssets(
  query: .allMediaSortedByCreationDateDescending,
  pageSize: 200
)

Reading a thumbnail (no-copy by nature)

let thumb = try await client.readImage(
  asset: asset,
  targetSize: CGSize(width: 300, height: 300),
  options: .init(deliveryMode: .fast)
)

Reading full-resolution image

let full = try await client.readOriginalImage(
  asset: asset,
  options: .init(deliveryMode: .highQuality, networkAccessAllowed: true)
)

Accessing video for playback (prefer AVAsset)

let video = try await client.openVideoAccess(
  asset: asset,
  options: .init(networkAccessAllowed: true, preferNoCopy: true)
)

if let avAsset = video.avAsset {
  // feed to AVPlayerItem
} else if let url = video.fileURL {
  // fallback if allowed
}

Persisting selections

// store LibreezyAssetRef in your app storage
let refs: [LibreezyAssetRef] = assets.map(\.ref)

// later:
let resolved = try await client.resolve(refs: refs)


⸻

Access strategy details (what “no-copy” means here)

LibLibreezy chooses the least-copy option in this priority order:

Images
	1.	PHImageManager.requestImage for thumbnails/previews
	2.	PHImageManager.requestImageDataAndOrientation for original bytes (may still be memory-only)
	3.	If a client explicitly asks for a file URL (rare), use staging and document that it’s a copy-like export

Videos
	1.	PHImageManager.requestAVAsset for playback (AVAsset)
	2.	If the client requests bytes (upload/export pipeline), attempt streaming via PHAssetResourceManager
	3.	If the OS forces a file-based export, only do it when:
	•	allowStagingToFileURL == true
	•	and we stage into a controlled temp directory with TTL cleanup

Important: iCloud-only items require networkAccessAllowed = true, and may still fail offline.

⸻

Error model

LibLibreezy should expose errors that are:
	•	predictable
	•	actionable
	•	map cleanly to UX

Suggested:
	•	LibreezyError.authorizationDenied
	•	LibreezyError.limitedSelectionEmpty
	•	LibreezyError.assetNotFoundOrNotPermitted(refID: String)
	•	LibreezyError.iCloudDownloadRequired
	•	LibreezyError.networkNotAllowed
	•	LibreezyError.exportNotAllowedByOptions
	•	LibreezyError.underlying(Error)

⸻

Demo app: Libreezy (reference UX)

The app demonstrates:
	1.	Onboarding screen
	•	explains why limited access is preferred
	•	“Select Photos & Videos” (requests limited access)
	2.	Library screen
	•	grid of visible assets
	•	“Add More…” button
	•	“Manage Access…” link
	3.	Detail screen
	•	image viewer
	•	video playback
	•	“Export / Share” action that is explicit about what it does
	4.	Debug screen (optional)
	•	shows authorization status
	•	counts visible assets
	•	shows staged file sizes + cleanup controls

⸻

Proposed project structure

Libreezy/
  Package.swift
  Sources/
    LibLibreezy/
      LibreezyClient.swift
      Authorization/
        LibreezyAuthorization.swift
        LimitedLibraryUX.swift
      Assets/
        LibreezyAsset.swift
        LibreezyAssetRef.swift
        AssetFetch.swift
        AssetResolver.swift
      Access/
        ImageAccess.swift
        VideoAccess.swift
        ResourceStreaming.swift
      Staging/
        StagingDirectory.swift
        StagingPolicy.swift
      Observation/
        PhotoLibraryObserver.swift
      Util/
        AsyncBridging.swift
        Logging.swift
  Apps/
    LibreezyApp/
      (SwiftUI demo app)
  Tests/
    LibLibreezyTests/

Note: you can ship the demo app either as an Xcode workspace containing a Swift Package + app target, or as an SPM package with an example app in a sibling directory.

⸻

Implementation notes (for the LLM)

These are “gotchas” that matter to correctness:

1) Limited access re-selection UX
	•	On iOS, there is a system UI for modifying the limited selection.
	•	You must also handle the case where the user never selects anything.

2) Persisting references
	•	Persist only PHAsset.localIdentifier and your own snapshots.
	•	Always re-fetch by identifiers at runtime.
	•	Never assume a persisted identifier is still permitted.

3) Concurrency and PhotoKit callbacks

PhotoKit APIs are callback-based. Wrap them carefully:
	•	Use withCheckedThrowingContinuation
	•	Ensure callbacks resume exactly once
	•	Consider cancellation semantics (Task cancellation)

4) iCloud assets
	•	If networkAccessAllowed is false, many requests will fail or return placeholders.
	•	If true, requests may take time; show progress where possible.

5) Memory pressure
	•	Don’t load full-resolution video bytes into memory by default.
	•	Prefer streaming patterns (AsyncSequence) for upload/export.

6) “No-copy” vs “temp file”

Some workflows (e.g., certain transcodes) will only work via file URLs. Libreezy:
	•	makes that opt-in
	•	contains it within staging
	•	cleans up aggressively

⸻

Roadmap
	•	v0: core authorization + asset listing + thumbnail + AVAsset playback
	•	v0.1: persisted refs + resolver + change observation
	•	v0.2: resource streaming for video upload pipelines
	•	v0.3: staging + TTL cleanup + quota
	•	v0.4: richer query API (albums, smart albums, media subtype filters)
	•	v1.0: hardened API + documentation + sample integrations

⸻

Privacy

Libreezy is designed to minimize data access:
	•	Default onboarding encourages Limited access
	•	Library only fetches metadata required for UI
	•	Export and staging require explicit developer enablement and explicit user actions

⸻

License

Choose one:
	•	MIT (recommended for adoption)
	•	Apache-2.0
	•	Proprietary (if you intend to commercialize)

⸻

Quickstart (third-party app integration)
	1.	Add LibLibreezy via Swift Package Manager
	2.	Request authorization with preferLimited: true
	3.	Fetch visible assets
	4.	Persist LibreezyAssetRef as needed
	5.	Access images/videos via the unified APIs

⸻

Glossary
	•	No-copy: do not import the user’s assets into your sandbox as your primary storage.
	•	Staging: temporary files created only when necessary and only when explicitly allowed.
	•	Limited Library: user-selected subset of photos/videos the app can access.

⸻

Status

Libreezy is an active design and implementation project. The README doubles as a design doc and implementation contract.

If you’re using an LLM to implement this:
	•	start by implementing the public API types
	•	then implement Authorization + basic fetch/list
	•	then add read access (thumbnail → image → AVAsset)
	•	then persistence + resolver + observation
	•	finally implement streaming + staging policies

