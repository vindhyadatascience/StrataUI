import Barn
import HarvestKit
import SwiftUI

struct CropsPage: View {
    @Environment(CropStore.self) private var store

    var body: some View {
        VStack {
            Text("title").font(.title)
            ForEach(store.crops) { crop in
                HStack {
                    Rectangle().fill(Color(.field)).frame(width: 20, height: 20)
                    Text(verbatim: "\(crop.name): \(crop.tons)")
                }
            }
            Rectangle().fill(Color("Barn")).frame(width: 40, height: 40).accessibilityIdentifier("barn")
            Text(verbatim: sharedName)
            BarnView()
        }
        .frame(minWidth: 300, minHeight: 300)
    }
}
