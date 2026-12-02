import Foundation

/// Un grupo de cosas que se pueden borrar, con su tamaño.
struct CleanupCategory: Identifiable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        case caches, logs, xcode, installers, devDependencies

        var title: String {
            switch self {
            case .caches: "Cachés de apps"
            case .logs: "Registros"
            case .xcode: "Xcode"
            case .installers: "Instaladores en Descargas"
            case .devDependencies: "Dependencias de proyectos"
            }
        }

        var symbol: String {
            switch self {
            case .caches: "archivebox"
            case .logs: "doc.text"
            case .xcode: "hammer"
            case .installers: "shippingbox"
            case .devDependencies: "folder.badge.gearshape"
            }
        }

        /// Las dependencias no vienen tildadas: podrías estar usando ese proyecto.
        var selectedByDefault: Bool { self != .devDependencies }

        /// Los instaladores van a la Papelera (por si querés recuperar uno). El
        /// resto se regenera solo y se borra directo, para liberar el espacio ya.
        var movesToTrash: Bool { self == .installers }
    }

    struct Item: Sendable {
        let url: URL
        let bytes: Int64
    }

    let kind: Kind
    let items: [Item]
    var id: Kind { kind }
    var bytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
}

/// Analiza y borra. Todo corre fuera del hilo principal y solo cuando el
/// usuario lo pide: no hay escaneos en segundo plano.
enum DiskCleaner {
    static let devDependencyNames: Set<String> = ["node_modules", ".next", ".vscode-test"]

    static func scan(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [CleanupCategory] {
        let library = home.appending(path: "Library")
        let xcode = library.appending(path: "Developer/Xcode")
        let candidates: [CleanupCategory.Kind: [URL]] = [
            .caches: children(of: library.appending(path: "Caches")).filter { !$0.lastPathComponent.hasPrefix("com.apple.") },
            .logs: children(of: library.appending(path: "Logs")),
            .xcode: children(of: xcode.appending(path: "DerivedData"))
                + children(of: xcode.appending(path: "iOS DeviceSupport"))
                + [library.appending(path: "Developer/CoreSimulator/Caches")],
            .installers: children(of: home.appending(path: "Downloads"))
                .filter { ["dmg", "pkg"].contains($0.pathExtension.lowercased()) },
            .devDependencies: ["Desktop", "Documents", "Developer", "Projects"]
                .flatMap { devDependencies(in: home.appending(path: $0)) },
        ]
        return CleanupCategory.Kind.allCases.compactMap { kind in
            let items = (candidates[kind] ?? [])
                .map { CleanupCategory.Item(url: $0, bytes: size(of: $0)) }
                .filter { $0.bytes > 0 }
            return items.isEmpty ? nil : CleanupCategory(kind: kind, items: items)
        }
    }

    struct Outcome: Sendable, Equatable {
        var freed: Int64 = 0
        /// Lo que no se pudo borrar (sin permiso o en uso): se saltea y se avisa.
        var failed: [String] = []
    }

    static func clean(_ categories: [CleanupCategory]) -> Outcome {
        var outcome = Outcome()
        for category in categories {
            for item in category.items {
                do {
                    if category.kind.movesToTrash {
                        try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
                    } else {
                        try FileManager.default.removeItem(at: item.url)
                    }
                    outcome.freed += item.bytes
                } catch {
                    outcome.failed.append(item.url.lastPathComponent)
                }
            }
        }
        return outcome
    }

    /// Tamaño real en disco de un archivo o carpeta (recorre todo su contenido).
    static func size(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        if let values = try? url.resourceValues(forKeys: keys), values.isRegularFile == true {
            return Int64(values.totalFileAllocatedSize ?? 0)
        }
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys)) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in enumerator {
            total += Int64((try? file.resourceValues(forKeys: keys))?.totalFileAllocatedSize ?? 0)
        }
        return total
    }

    private static func children(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    }

    /// Busca carpetas de dependencias hasta 6 niveles de profundidad, sin
    /// entrar en ellas (un node_modules dentro de otro no se cuenta dos veces).
    private static func devDependencies(in root: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey]) else { return [] }
        var found: [URL] = []
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            guard values?.isDirectory == true else { continue }
            let name = url.lastPathComponent
            if devDependencyNames.contains(name) {
                found.append(url)
                enumerator.skipDescendants()
            } else if name == ".git" || values?.isPackage == true || enumerator.level >= 6 {
                enumerator.skipDescendants()
            }
        }
        return found
    }
}
