import Foundation
import TepCore

#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(PhotosUI)
@_exported import PhotosUI
#else
public typealias PhotosPickerFilter = TepPhotosPickerFilter
public typealias PhotosPickerItem = TepPhotosPickerItem
public typealias PhotosPickerSelectionBehavior = TepPhotosPickerSelectionBehavior
public typealias PhotosPicker = TepPhotosPicker
#endif
