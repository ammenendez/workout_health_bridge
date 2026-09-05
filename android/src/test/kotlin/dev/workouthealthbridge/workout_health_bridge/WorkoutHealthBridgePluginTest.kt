package dev.workouthealthbridge.workout_health_bridge
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.mockito.Mockito
import kotlin.test.Test
internal class WorkoutHealthBridgePluginTest {
    @Test fun routeConsentRequiresForeground() {
        val plugin = WorkoutHealthBridgePlugin()
        val result = Mockito.mock(MethodChannel.Result::class.java)
        plugin.onMethodCall(MethodCall("requestRouteConsent", mapOf("id" to "synthetic")), result)
        Mockito.verify(result).error("foregroundRequired", "A foreground activity and workout ID are required", null)
    }
}
