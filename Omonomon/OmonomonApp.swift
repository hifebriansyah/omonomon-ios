import SwiftUI

@main
struct OmonomonApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup { Root(model: model).preferredColorScheme(.dark).tint(.brand) } // like the website, which has one theme only
    }
}
