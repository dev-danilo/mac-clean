import Darwin
import FileWalker
import Foundation
import Scanners

let usage = "uso: walker-bench measure|tree|files|junk|duplicates|photos <pasta> [--packages] [--all-volumes] [--threads N] [--min-size bytes] [--repeat N] [--hold]"
let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 2, ["measure", "tree", "files", "junk", "duplicates", "photos"].contains(arguments[0]) else {
    print(usage)
    exit(2)
}

func value(after flag: String) -> String? {
    guard let index = arguments.firstIndex(of: flag) else { return nil }
    guard arguments.indices.contains(index + 1) else {
        print(usage)
        exit(2)
    }
    return arguments[index + 1]
}

func megabytes(_ bytes: UInt64) -> String {
    (Double(bytes) / 1_048_576).formatted(.number.precision(.fractionLength(1))) + " MB"
}

func report(_ summary: WalkSummary, elapsed: Duration) {
    print("tempo: \(elapsed.formatted(.units(allowed: [.seconds, .milliseconds], width: .abbreviated)))")
    print("itens: \(summary.items)  pastas: \(summary.directories)")
    print("alocado: \(summary.allocatedBytes) bytes (\(summary.allocatedBytes / 1024) KiB)")
    print("inacessíveis: \(summary.inaccessibleDirectories)  ilegíveis: \(summary.unreadableEntries)  outros volumes: \(summary.skippedMountPoints)  hard links repetidos: \(summary.duplicateHardLinks)")
}

let mode = arguments[0]
let root = URL(filePath: arguments[1])
let packageExtensions = arguments.contains("--packages") ? WalkOptions.defaultPackageExtensions : []
let staysOnDevice = !arguments.contains("--all-volumes")
let minimumSize = value(after: "--min-size").flatMap { UInt64($0) } ?? 100_000_000
let options = value(after: "--threads").flatMap { Int($0) }.map {
    WalkOptions(staysOnDevice: staysOnDevice, packageExtensions: packageExtensions, maxConcurrency: $0)
} ?? WalkOptions(staysOnDevice: staysOnDevice, packageExtensions: packageExtensions)
let walker = FileWalker(options: options)

print("threads: \(options.maxConcurrency)")
print("memória antes: \(megabytes(Footprint.now().current))")
let clock = ContinuousClock()
let start = clock.now
let progressEvents = EventCounter()

switch mode {
case "measure":
    let summary = try await walker.measure(root) { _ in progressEvents.increment() }
    report(summary, elapsed: clock.now - start)
case "files":
    let search = try await walker.files(under: root, progress: { _ in progressEvents.increment() }) { attributes in
        attributes.allocatedSize >= minimumSize && attributes.kind != .directory
    }
    report(search.summary, elapsed: clock.now - start)
    print("arquivos ≥ \(minimumSize) bytes: \(search.files.count), pacotes entre eles: \(search.files.count { $0.isPackage })")
case "duplicates":
    let groups = try await DuplicateScanner(roots: [root]).scan()
    print("tempo: \((clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds], width: .abbreviated)))")
    print("grupos: \(groups.count)  cópias: \(groups.reduce(0) { $0 + $1.files.count - 1 })  clones: \(groups.reduce(0) { $0 + $1.clones.count })")
case "photos":
    let groups = try await SimilarPhotoScanner(roots: [root], threshold: value(after: "--threshold").flatMap { Double($0) } ?? 0.3).scan()
    print("tempo: \((clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds], width: .abbreviated)))")
    print("grupos: \(groups.count)  fotos neles: \(groups.reduce(0) { $0 + $1.photos.count })")
case "junk":
    try await JunkBench.run(home: root, clock: clock, start: start)
default:
    func buildAndReport() async throws {
        let partials = EventCounter()
        let countPartial: @Sendable (SpaceMap) -> Void = { _ in partials.increment() }
        let tree = try await walker.spaceTree(
            of: root,
            progress: { _ in progressEvents.increment() },
            partial: arguments.contains("--partial") ? countPartial : nil
        )
        print("visões parciais: \(partials.value)")
        report(tree.summary, elapsed: clock.now - start)
        print("nós: \(tree.nodeCount)  raiz: \(tree.size(of: tree.rootID)) bytes")
        print("memória com a árvore: \(megabytes(Footprint.now().current))")
        let mapStart = clock.now
        let map = tree.map(at: [])
        print("mapa da raiz: \((clock.now - mapStart).formatted(.units(allowed: [.milliseconds], width: .abbreviated, fractionalPart: .show(length: 1)))), \(map.focus.children.count) itens listados")
    }
    let repetitions = value(after: "--repeat").flatMap { Int($0) } ?? 1
    for round in 1...max(repetitions, 1) {
        try await buildAndReport()
        print("memória depois de liberar (\(round)): \(megabytes(Footprint.now().current))")
    }
    malloc_zone_pressure_relief(nil, 0)
    print("memória depois do pressure relief: \(megabytes(Footprint.now().current))")
    if arguments.contains("--hold") {
        print("pid \(getpid())")
        try await Task.sleep(for: .seconds(20))
    }
}

print("eventos de progresso: \(progressEvents.value)")
print("pico de memória: \(megabytes(Footprint.now().peak))")
