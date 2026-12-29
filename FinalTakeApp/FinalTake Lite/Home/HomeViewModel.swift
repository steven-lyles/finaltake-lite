import FinalTakeCore
import Observation

/// The photos on Home and the rules for what the buttons may do.
@Observable
final class HomeViewModel {
  fileprivate(set) var photos: [SelectedPhoto]
  /// How much of the library the user has shared. Drives the notices on Home.
  fileprivate(set) var access: PhotoAccess
  /// True once the user has removed, added, cleared or generated. Auto-load then leaves the set alone.
  fileprivate(set) var userChangedSet = false
  fileprivate(set) var limitedNoticeDismissed = false
  /// The photo library, also used to load full-size photos and the base photo's metadata.
  let library: any PhotoLibraryProviding
  fileprivate var isRefreshing = false
  /// Runs the engine and decides what to show when it finishes.
  let generation: GenerationController

  init(
    photos: [SelectedPhoto] = [],
    library: any PhotoLibraryProviding = SystemPhotoLibrary(),
    generation: GenerationController = GenerationController()
  ) {
    self.photos = photos
    self.library = library
    self.generation = generation
    self.access = library.currentAccess
    // Photos handed in at the start (previews and tests) are a set that is already decided,
    // so auto-load must not replace them.
    self.userChangedSet = !photos.isEmpty
  }

  /// Generate needs at least the engine's minimum number of photos.
  var canGenerate: Bool { photos.count >= FinalTakeEngine.minimumImageCount }

  /// Generate also waits while an earlier run is still stopping after Cancel.
  var canStartGenerating: Bool { canGenerate && !generation.isBusy }

  /// Reset is available as soon as there is one photo to clear.
  var canReset: Bool { !photos.isEmpty }

  /// How many more photos the set can take.
  var freePlaces: Int { PhotoSetRules.freePlaces(whenHolding: photos.count) }

  /// The photo picker is closed once the set is full.
  var canAddPhotos: Bool { freePlaces > 0 }

  /// Shows "Add at least 2 photos" until Generate becomes possible.
  var needsMorePhotos: Bool { !canGenerate }

  /// The notice for limited access, until the user dismisses it.
  var showsLimitedNotice: Bool { access == .limited && !limitedNoticeDismissed }

  /// The "Allow photo access" message. It belongs to the no-photos screen.
  var showsDeniedNotice: Bool { access == .denied && photos.isEmpty }

  /// Removes a photo from the set. The photo stays in the library.
  func remove(_ photo: SelectedPhoto) {
    photos.removeAll { $0.id == photo.id }
    userChangedSet = true
    generation.clearBestPhotoMark()
  }

  /// Clears the set at once, without a prompt.
  func reset() {
    photos.removeAll()
    userChangedSet = true
    generation.clearBestPhotoMark()
  }

  func dismissLimitedNotice() {
    limitedNoticeDismissed = true
  }

  /// Builds the Final Take from the photos on Home. The set counts as changed, so auto-load leaves it alone.
  func generate() {
    guard canStartGenerating else { return }
    userChangedSet = true
    generation.start(photos: photos, library: library)
  }
}

// MARK: - Photo library

extension HomeViewModel {
  /// On launch: asks for access the first time, then loads the latest shots.
  func start() async {
    access = await library.requestAccess()
    await autoLoad()
  }

  /// When the app returns from the background, or the user changed what the app may see.
  /// Reloads the latest shots only if the user hasn't changed the set. Otherwise it
  /// just drops chosen photos that have since been deleted from the library.
  func refreshFromLibrary() async {
    access = library.currentAccess
    if userChangedSet {
      await dropDeletedPhotos()
    } else {
      await autoLoad()
    }
  }

  /// Adds photos from the system picker. Duplicates and photos beyond the limit are skipped.
  func addPickedPhotos(_ picked: [SelectedPhoto]) {
    photos = PhotoSetRules.adding(picked, to: photos)
    userChangedSet = true
    generation.clearBestPhotoMark()
  }

  private func autoLoad() async {
    guard !isRefreshing else { return }
    isRefreshing = true
    defer { isRefreshing = false }
    guard access == .full || access == .limited else {
      if !userChangedSet { photos = [] }
      return
    }
    let group = PhotoSetRules.autoLoadGroup(
      newestFirst: await library.newestPhotos(limit: PhotoSetRules.autoLoadLimit)
    )
    let loaded = await thumbnails(for: group)
    // The user may have acted while photos were loading.
    guard !userChangedSet else { return }
    photos = loaded.count >= FinalTakeEngine.minimumImageCount ? loaded : []
  }

  /// Thumbnails for `group`, reusing the ones already on Home.
  private func thumbnails(for group: [LibraryPhoto]) async -> [SelectedPhoto] {
    var result: [SelectedPhoto] = []
    for entry in group {
      if let existing = photos.first(where: { $0.id == entry.id }) {
        result.append(existing)
      } else if let image = await library.thumbnail(for: entry.id) {
        result.append(SelectedPhoto(id: entry.id, thumbnail: image, captureDate: entry.captureDate))
      }
    }
    return result
  }

  /// Drops photos deleted from the library. Only possible with full access: with limited
  /// or denied access a missing photo may just be outside what the app can see.
  private func dropDeletedPhotos() async {
    guard access == .full, !photos.isEmpty else { return }
    let remaining = await library.identifiersStillInLibrary(from: photos.map(\.id))
    photos.removeAll { !remaining.contains($0.id) }
  }
}
