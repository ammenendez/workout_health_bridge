import Flutter
import HealthKit
import XCTest
@testable import workout_health_bridge
class RunnerTests: XCTestCase {
  func testAvailabilityMatchesHealthKit() {
    let plugin = WorkoutHealthBridgePlugin()
    let completed = expectation(description: "Availability returns")
    plugin.handle(FlutterMethodCall(methodName: "isAvailable", arguments: nil)) { result in
      XCTAssertEqual(result as? Bool, HKHealthStore.isHealthDataAvailable())
      completed.fulfill()
    }
    waitForExpectations(timeout: 1)
  }
}
