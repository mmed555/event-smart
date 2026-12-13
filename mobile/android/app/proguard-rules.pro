# Release builds shrink code with R8. Keep the Flutter plugins' Android
# classes intact so their platform channels still find their methods.
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keepclassmembers class kotlin.coroutines.** { *; }
-dontwarn io.flutter.embedding.**

# mobile_scanner uses CameraX + ML Kit barcode scanning; R8 full mode (AGP 8+)
# can strip ML Kit classes, which shows up as "An unexpected error occurred".
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_barcode.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-keep class androidx.camera.** { *; }
-dontwarn com.google.mlkit.**
