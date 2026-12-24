// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MiUso",
    platforms: [.macOS(.v15)],
    targets: [
        // Datos y cálculos, sin interfaz: es lo que comprueban las pruebas.
        .target(name: "Nucleo", linkerSettings: [.linkedLibrary("sqlite3")]),
        // Colores, formatos y dibujos que comparten la app y los widgets.
        .target(name: "Dibujo", dependencies: ["Nucleo"]),
        .executableTarget(name: "MiUso", dependencies: ["Nucleo", "Dibujo"]),
        // La extensión de widgets. construir.sh la mete dentro de la app.
        .executableTarget(name: "MiUsoWidget", dependencies: ["Nucleo", "Dibujo"], path: "Sources/Widget",
                          swiftSettings: [.unsafeFlags(["-application-extension"])],
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain", "-Xlinker", "-application_extension"])]),
        .testTarget(name: "NucleoTests", dependencies: ["Nucleo"]),
    ]
)
