// Stand-ins for the H&M-internal modules PhotoVirtualTryOnViewController.swift imports
// (FabricResources, HMAssets, Log) and the one H&M type it calls (VirtualTryOnConfiguration).
// Only the members that file uses exist here. None of them affect the scan: they are the
// background colour, the close icon, a log sink and gender normalisation.

import UIKit

// MARK: - FabricResources: `.fdsColor(.fdsBackgroundDefault)`

extension UIColor {
    enum FDSColorToken {
        case fdsBackgroundDefault
    }

    static func fdsColor(_ token: FDSColorToken) -> UIColor {
        switch token {
        case .fdsBackgroundDefault: return .systemBackground
        }
    }
}

// MARK: - HMAssets: `.dsIcon(.close, size: .small)`

extension UIImage {
    enum DSIcon {
        case close
    }

    enum DSIconSize {
        case small
    }

    static func dsIcon(_ icon: DSIcon, size: DSIconSize) -> UIImage? {
        switch icon {
        case .close:
            return UIImage(systemName: "xmark",
                           withConfiguration: UIImage.SymbolConfiguration(scale: .small))
        }
    }
}

// MARK: - Log: `Log.log(category: .pdp, message:)`

/// H&M's logger, printed to the Xcode console with a prefix so it can be filtered.
enum Log {
    enum Category: String {
        case pdp
    }

    static func log(category: Category, message: String) {
        print("[HMLog/\(category.rawValue)] \(message)")
    }
}

// MARK: - VirtualTryOnConfiguration.normalizedGender

/// Called by the controller when a COMPONENT_CALLBACK carries a gender. The page reports
/// "male" or "female"; anything else is treated as no answer.
enum VirtualTryOnConfiguration {
    static func normalizedGender(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return nil
        }
        return ["male", "female"].contains(value) ? value : nil
    }
}
