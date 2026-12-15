import Foundation

enum AppResources {
    static let bundle: Bundle = {
        if Bundle.main.bundleURL.pathExtension == "app" {
            guard let url = Bundle.main.url(forResource: "App_APerfectLittleWorld", withExtension: "bundle"),
                  let bundle = Bundle(url: url) else {
                fatalError("The application's resource bundle is missing or invalid.")
            }
            return bundle
        }
        return .module
    }()
}
