import Darwin

enum MemoryRelief {
    @concurrent
    static func trim() async {
        _ = malloc_zone_pressure_relief(nil, 0)
    }
}
