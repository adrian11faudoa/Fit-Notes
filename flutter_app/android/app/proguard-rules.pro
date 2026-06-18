# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Google Sign-In
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**

# AdMob
-keep class com.google.android.gms.ads.** { *; }

# RevenueCat
-keep class com.revenuecat.purchases.** { *; }

# SQLite / SQLCipher (drift)
-keep class net.sqlcipher.** { *; }
-keep class net.sqlcipher.database.** { *; }

# OkHttp (used by Dio under the hood on Android)
-dontwarn okhttp3.**
-dontwarn okio.**
-keepnames class okhttp3.internal.publicsuffix.PublicSuffixDatabase

# Prevent stripping of annotations used by JSON serialisation
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes Exceptions
