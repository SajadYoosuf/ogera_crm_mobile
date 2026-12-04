# Flutter wrapper
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_foreground_task
-keep class com.pravera.flutter_foreground_task.** { *; }

# flutter_secure_storage
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# sqflite
-keep class com.tekartik.sqflite.** { *; }

# Keep JSON-serialisable model fields (Dart compiled to JVM via kotlin interop)
-keepattributes *Annotation*
-keepattributes Signature

# Suppress warnings from okhttp/okio pulled in by Flutter engine
-dontwarn okhttp3.**
-dontwarn okio.**
