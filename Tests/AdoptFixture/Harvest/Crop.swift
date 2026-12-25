import Foundation
import HarvestKit
#if os(iOS)
import WidgetKit
#endif

@Observable final class CropStore {
    #if RIPE
    var crops = [Crop(name: "Barley", tons: 12), Crop(name: "Rye", tons: 7)]
    #endif
}
