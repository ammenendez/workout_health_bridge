package dev.workouthealthbridge.workout_health_bridge

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.ExerciseSessionRecord
import kotlinx.coroutines.*
import android.content.Intent
import androidx.health.connect.client.contracts.ExerciseRouteRequestContract
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/** Foreground-only, explicit per-workout route consent. No logging or persistence. */
class WorkoutHealthBridgePlugin : FlutterPlugin, MethodChannel.MethodCallHandler,
    ActivityAware, PluginRegistry.ActivityResultListener {
    private lateinit var context: Context
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var channel: MethodChannel
    private var binding: ActivityPluginBinding? = null
    private var pending: MethodChannel.Result? = null
    private val requestCode = 48621
    private val contract = ExerciseRouteRequestContract()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "workout_health_bridge")
        channel.setMethodCallHandler(this)
    }
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "readDetails") {
            val id = call.argument<String>("id")
            if (id.isNullOrBlank()) { result.error("invalidId", "Workout ID is required", null); return }
            scope.launch {
                try {
                    val workout = HealthConnectClient.getOrCreate(context).readRecord(ExerciseSessionRecord::class, id).record
                    result.success(mapOf("laps" to workout.laps.map { lap -> mapOf(
                        "startedAt" to lap.startTime.toEpochMilli(), "endedAt" to lap.endTime.toEpochMilli(),
                        "distanceMeters" to lap.length?.inMeters
                    ) }))
                } catch (_: Exception) { result.error("readFailed", "Workout details read failed", null) }
            }
            return
        }
        if (call.method != "requestRouteConsent") { result.notImplemented(); return }
        val activity = binding?.activity
        val id = call.argument<String>("id")
        if (activity == null || id.isNullOrBlank()) {
            result.error("foregroundRequired", "A foreground activity and workout ID are required", null)
            return
        }
        if (pending != null) { result.error("busy", "Route consent already pending", null); return }
        try {
            pending = result
            activity.startActivityForResult(contract.createIntent(activity, id), requestCode)
        } catch (_: Exception) {
            pending = null
            result.error("routeConsentUnavailable", "Route consent is unavailable", null)
        }
    }
    override fun onActivityResult(code: Int, resultCode: Int, data: Intent?): Boolean {
        if (code != requestCode) return false
        val callback = pending ?: return true
        pending = null
        try {
            val route = contract.parseResult(resultCode, data)
            callback.success(route?.route?.map { point -> mapOf(
                "timestamp" to point.time.toEpochMilli(),
                "latitude" to point.latitude, "longitude" to point.longitude,
                "altitudeMeters" to point.altitude?.inMeters,
                "horizontalAccuracyMeters" to point.horizontalAccuracy?.inMeters
            ) })
        } catch (_: Exception) { callback.error("routeReadFailed", "Route could not be read", null) }
        return true
    }
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        this.binding = binding
        binding.addActivityResultListener(this)
    }
    override fun onDetachedFromActivityForConfigChanges() {
        binding?.removeActivityResultListener(this)
        binding = null
    }
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)
    override fun onDetachedFromActivity() {
        onDetachedFromActivityForConfigChanges()
        pending?.error("activityDetached", "Activity detached", null)
        pending = null
    }
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        scope.cancel()
        channel.setMethodCallHandler(null)
        onDetachedFromActivity()
    }
}
