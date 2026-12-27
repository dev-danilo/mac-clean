import Testing
@testable import SystemMonitor

@Suite struct ComponentTemperaturesTests {
    @Test func takesTheHottestSensorOfEachComponent() {
        let temperatures = ComponentTemperatures(readings: [
            SensorReading(name: "PMU tdie1", celsius: 40),
            SensorReading(name: "PMU tdie2", celsius: 55),
            SensorReading(name: "PMU tcal", celsius: 90),
            SensorReading(name: "NAND CH0 temp", celsius: 30),
            SensorReading(name: "gas gauge battery", celsius: 25)
        ])
        #expect(temperatures == ComponentTemperatures(chip: 55, storage: 30, battery: 25))
    }

    @Test(arguments: [TemperatureComponent.chip, .storage, .battery])
    func isExpectedUpToTheLimit(component: TemperatureComponent) {
        #expect(component.isExpected(component.expectedLimit))
        #expect(!component.isExpected(component.expectedLimit + 1))
    }

    @Test func dropsImpossibleValues() {
        let temperatures = ComponentTemperatures(readings: [
            SensorReading(name: "PMU tdie1", celsius: -9201),
            SensorReading(name: "NAND CH0 temp", celsius: 0),
            SensorReading(name: "gas gauge battery", celsius: 200)
        ])
        #expect(temperatures == ComponentTemperatures())
    }
}
