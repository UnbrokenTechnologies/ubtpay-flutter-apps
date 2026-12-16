package `in`.ubtpay.ubtpay

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
  private val locationChannelName = "in.ubtpay.app/location"

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, locationChannelName)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "getSecurityLocation" -> fetchSecurityLocation(result)
          else -> result.notImplemented()
        }
      }
  }

  private fun hasLocationPermission(): Boolean {
    val fine =
      ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
        PackageManager.PERMISSION_GRANTED
    val coarse =
      ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) ==
        PackageManager.PERMISSION_GRANTED
    return fine || coarse
  }

  @SuppressLint("MissingPermission")
  private fun fetchSecurityLocation(result: MethodChannel.Result) {
    if (!hasLocationPermission()) {
      result.error("PERMISSION_DENIED", "Location permission is not granted.", null)
      return
    }

    val manager = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
    if (manager == null) {
      result.error("LOCATION_UNAVAILABLE", "LocationManager unavailable.", null)
      return
    }

    val providers = buildList {
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
        manager.isProviderEnabled(LocationManager.FUSED_PROVIDER)
      ) {
        add(LocationManager.FUSED_PROVIDER)
      }
      if (manager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
        add(LocationManager.GPS_PROVIDER)
      }
      if (manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
        add(LocationManager.NETWORK_PROVIDER)
      }
      if (manager.isProviderEnabled(LocationManager.PASSIVE_PROVIDER)) {
        add(LocationManager.PASSIVE_PROVIDER)
      }
    }

    val bestLastKnown = bestLastKnownLocation(manager, providers)

    val activeProvider = providers.firstOrNull { it != LocationManager.PASSIVE_PROVIDER }
    if (activeProvider == null) {
      if (bestLastKnown != null) {
        completeWithLocation(bestLastKnown, "last_known", result)
      } else {
        result.error("LOCATION_SERVICES_OFF", "Device location services are disabled.", null)
      }
      return
    }

    val finished = AtomicBoolean(false)
    val mainHandler = Handler(Looper.getMainLooper())

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
      val cancellation = CancellationSignal()
      val timeoutRunnable = Runnable {
        if (finished.compareAndSet(false, true)) {
          cancellation.cancel()
          if (bestLastKnown != null) {
            completeWithLocation(bestLastKnown, "last_known", result)
          } else {
            result.error("LOCATION_TIMEOUT", "Could not acquire current location in time.", null)
          }
        }
      }
      mainHandler.postDelayed(timeoutRunnable, 6000)

      try {
        manager.getCurrentLocation(
          activeProvider,
          cancellation,
          mainExecutor,
        ) { location ->
          mainHandler.removeCallbacks(timeoutRunnable)
          if (finished.compareAndSet(false, true)) {
            val chosen = location ?: bestLastKnown
            val source = if (location != null) activeProvider else "last_known"
            if (chosen != null) {
              completeWithLocation(chosen, source, result)
            } else {
              result.error("LOCATION_UNAVAILABLE", "No location fix returned.", null)
            }
          }
        }
      } catch (e: Exception) {
        mainHandler.removeCallbacks(timeoutRunnable)
        if (finished.compareAndSet(false, true)) {
          if (bestLastKnown != null) {
            completeWithLocation(bestLastKnown, "last_known", result)
          } else {
            result.error("LOCATION_ERROR", e.message, null)
          }
        }
      }
      return
    }

    // Legacy Android API < 30 single-update path with 6-second timeout fallback.
    lateinit var listener: LocationListener
    val timeoutRunnable = Runnable {
      if (finished.compareAndSet(false, true)) {
        try {
          manager.removeUpdates(listener)
        } catch (_: Exception) {}
        if (bestLastKnown != null) {
          completeWithLocation(bestLastKnown, "last_known", result)
        } else {
          result.error("LOCATION_TIMEOUT", "Could not acquire current location in time.", null)
        }
      }
    }

    listener = object : LocationListener {
      override fun onLocationChanged(location: Location) {
        mainHandler.removeCallbacks(timeoutRunnable)
        try {
          manager.removeUpdates(this)
        } catch (_: Exception) {}
        if (finished.compareAndSet(false, true)) {
          completeWithLocation(location, activeProvider, result)
        }
      }

      @Deprecated("Deprecated in Android API 29")
      override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

      override fun onProviderEnabled(provider: String) {}

      override fun onProviderDisabled(provider: String) {}
    }

    mainHandler.postDelayed(timeoutRunnable, 6000)
    try {
      @Suppress("DEPRECATION")
      manager.requestSingleUpdate(activeProvider, listener, Looper.getMainLooper())
    } catch (e: Exception) {
      mainHandler.removeCallbacks(timeoutRunnable)
      if (finished.compareAndSet(false, true)) {
        if (bestLastKnown != null) {
          completeWithLocation(bestLastKnown, "last_known", result)
        } else {
          result.error("LOCATION_ERROR", e.message, null)
        }
      }
    }
  }

  @SuppressLint("MissingPermission")
  private fun bestLastKnownLocation(manager: LocationManager, providers: List<String>): Location? {
    var best: Location? = null
    for (p in providers) {
      val loc = try {
        manager.getLastKnownLocation(p)
      } catch (_: Exception) {
        null
      } ?: continue
      if (best == null || loc.time > best.time) {
        best = loc
      }
    }
    return best
  }

  private fun completeWithLocation(
    location: Location,
    providerLabel: String,
    result: MethodChannel.Result,
  ) {
    val deviceLabel = "Android ${Build.MANUFACTURER} ${Build.MODEL} (SDK ${Build.VERSION.SDK_INT})"
    val timestamp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
      Instant.now().toString()
    } else {
      location.time.toString()
    }

    Thread {
      val locality = resolveLocality(location.latitude, location.longitude)
      val payload = hashMapOf<String, Any?>(
        "latitude" to location.latitude,
        "longitude" to location.longitude,
        "accuracyMeters" to location.accuracy.toDouble(),
        "provider" to providerLabel,
        "locality" to locality,
        "deviceInfo" to deviceLabel,
        "capturedAt" to timestamp,
      )
      runOnUiThread {
        result.success(payload)
      }
    }.start()
  }

  @Suppress("DEPRECATION")
  private fun resolveLocality(lat: Double, lng: Double): String? {
    return try {
      if (!Geocoder.isPresent()) return null
      val geocoder = Geocoder(this, Locale.getDefault())
      val addresses = geocoder.getFromLocation(lat, lng, 1)
      val first = addresses?.firstOrNull() ?: return null
      val parts = listOfNotNull(
        first.locality?.takeIf { it.isNotBlank() },
        first.adminArea?.takeIf { it.isNotBlank() },
        first.countryCode?.takeIf { it.isNotBlank() },
      )
      if (parts.isEmpty()) null else parts.joinToString(", ")
    } catch (_: Exception) {
      null
    }
  }
}
