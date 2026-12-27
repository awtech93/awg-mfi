package com.alphawolfgoals.awg_flutter_client_portal

import android.app.Application
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions

/**
 * Initializes the default FirebaseApp natively on cold/background OS wake-ups
 * using the public Firebase SDK options cached by Flutter from Supabase
 * `get_fi_mobile_push_client_config`, enabling terminated lock-screen push
 * delivery once an FI Partner enters Firebase settings in the FI or Admin Portal.
 */
class AwgApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        try {
            if (FirebaseApp.getApps(this).isEmpty()) {
                val prefs = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                val projectId = prefs.getString("flutter.awg_fcm_project_id", null)?.trim()
                val apiKey = prefs.getString("flutter.awg_fcm_api_key", null)?.trim()
                val appId = prefs.getString("flutter.awg_fcm_app_id", null)?.trim()
                val senderId = prefs.getString("flutter.awg_fcm_sender_id", null)?.trim()
                val storageBucket = prefs.getString("flutter.awg_fcm_storage_bucket", null)?.trim()

                if (!projectId.isNullOrEmpty() &&
                    !apiKey.isNullOrEmpty() &&
                    !appId.isNullOrEmpty() &&
                    !senderId.isNullOrEmpty()
                ) {
                    val builder = FirebaseOptions.Builder()
                        .setProjectId(projectId)
                        .setApiKey(apiKey)
                        .setApplicationId(appId)
                        .setGcmSenderId(senderId)

                    if (!storageBucket.isNullOrEmpty()) {
                        builder.setStorageBucket(storageBucket)
                    }

                    FirebaseApp.initializeApp(this, builder.build())
                }
            }
        } catch (_: Throwable) {
            // Safely continue even before FI push credentials are configured.
        }
    }
}
