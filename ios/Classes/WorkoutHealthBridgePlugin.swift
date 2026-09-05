import Flutter
import HealthKit
import CoreLocation

/// Only queried health values are returned to Dart; no storage or logging.
public class WorkoutHealthBridgePlugin: NSObject, FlutterPlugin {
  private let store = HKHealthStore()
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "workout_health_bridge", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(WorkoutHealthBridgePlugin(), channel: channel)
  }
  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "isAvailable" { result(HKHealthStore.isHealthDataAvailable()); return }
    guard call.method == "readRoute" || call.method == "readDetails",
          let arguments = call.arguments as? [String: Any],
          let id = arguments["id"] as? String, let uuid = UUID(uuidString: id) else {
      result(FlutterMethodNotImplemented); return
    }
    let query = HKSampleQuery(sampleType: HKObjectType.workoutType(),
      predicate: HKQuery.predicateForObject(with: uuid), limit: 1, sortDescriptors: nil) { _, samples, error in
      guard error == nil else { self.fail(result); return }
      guard let workout = samples?.first as? HKWorkout else {
        DispatchQueue.main.async { result(nil) }; return
      }
      if call.method == "readDetails" {
        let laps: [[String: Any]] = (workout.workoutEvents ?? []).filter {
          $0.type == .lap && $0.dateInterval.duration > 0
        }.map { event in [
          "startedAt": Int(event.dateInterval.start.timeIntervalSince1970 * 1000),
          "endedAt": Int(event.dateInterval.end.timeIntervalSince1970 * 1000)
        ] }
        let gain = (workout.metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for: .meter())
        var details: [String: Any] = ["activeDurationSeconds": workout.duration, "laps": laps]
        if let gain = gain { details["elevationGainMeters"] = gain }
        DispatchQueue.main.async { result(details) }
      } else { self.readRoute(workout, result: result) }
    }
    store.execute(query)
  }
  private func fail(_ result: @escaping FlutterResult) {
    DispatchQueue.main.async { result(FlutterError(code: "readFailed", message: "HealthKit read failed", details: nil)) }
  }
  private func readRoute(_ workout: HKWorkout, result: @escaping FlutterResult) {
    // Native relationship is essential: third-party routes need not carry our metadata.
    let query = HKSampleQuery(sampleType: HKSeriesType.workoutRoute(),
      predicate: HKQuery.predicateForObjects(from: workout), limit: HKObjectQueryNoLimit,
      sortDescriptors: nil) { _, samples, error in
      guard error == nil else { self.fail(result); return }
      let routes = samples as? [HKWorkoutRoute] ?? []
      self.readRouteSeries(routes, index: 0, points: [], result: result)
    }
    store.execute(query)
  }
  private func readRouteSeries(_ routes: [HKWorkoutRoute], index: Int,
      points: [[String: Any]], result: @escaping FlutterResult) {
    if index == routes.count {
      let sorted = points.sorted { ($0["timestamp"] as? Int ?? 0) < ($1["timestamp"] as? Int ?? 0) }
      DispatchQueue.main.async { result(sorted) }; return
    }
    var accumulated = points
    let query = HKWorkoutRouteQuery(route: routes[index]) { _, locations, done, error in
      guard error == nil else { self.fail(result); return }
      accumulated.append(contentsOf: (locations ?? []).map { location in
        var point: [String: Any] = ["timestamp": Int(location.timestamp.timeIntervalSince1970 * 1000),
          "latitude": location.coordinate.latitude, "longitude": location.coordinate.longitude]
        if location.verticalAccuracy >= 0 { point["altitudeMeters"] = location.altitude }
        if location.horizontalAccuracy >= 0 { point["horizontalAccuracyMeters"] = location.horizontalAccuracy }
        return point
      })
      if done { self.readRouteSeries(routes, index: index + 1, points: accumulated, result: result) }
    }
    store.execute(query)
  }
}
