package com.goftech.assanjewell

import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private val CHANNEL = "whatsapp_share"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            if (call.method == "shareToWhatsApp") {
                val phone    = call.argument<String>("phone")    ?: ""
                val filePath = call.argument<String>("filePath") ?: ""
                val message  = call.argument<String>("message")  ?: ""

                try {
                    val file = File(filePath)
                    val fileUri: Uri = FileProvider.getUriForFile(
                        this,
                        "com.goftech.assanjewell.fileprovider",
                        file
                    )

                    val waPackage = when {
                        isPackageInstalled("com.whatsapp")     -> "com.whatsapp"
                        isPackageInstalled("com.whatsapp.w4b") -> "com.whatsapp.w4b"
                        else -> null
                    }

                    if (waPackage == null) {
                        result.error("WA_NOT_FOUND", "WhatsApp install nahi hai", null)
                        return@setMethodCallHandler
                    }

                    val cleanPhone = phone.replace(Regex("[^0-9]"), "")

                    // PDF + number dono ek saath — yeh most compatible approach hai
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = "application/pdf"
                        putExtra(Intent.EXTRA_STREAM, fileUri)
                        putExtra(Intent.EXTRA_TEXT, message)
                        // Yeh teen lines customer number target karte hain
                        putExtra("jid", "$cleanPhone@s.whatsapp.net")
                        putExtra(Intent.EXTRA_PHONE_NUMBER, cleanPhone)
                        putExtra("phone", cleanPhone)
                        setPackage(waPackage)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }

                    startActivity(intent)
                    result.success(true)

                } catch (e: Exception) {
                    result.error("WHATSAPP_ERROR", e.message, null)
                }

            } else {
                result.notImplemented()
            }
        }
    }

    private fun isPackageInstalled(packageName: String): Boolean {
        return try {
            packageManager.getPackageInfo(packageName, 0)
            true
        } catch (e: Exception) {
            false
        }
    }
}