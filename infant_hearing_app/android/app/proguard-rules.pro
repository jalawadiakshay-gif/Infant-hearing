# Release-build (R8) rules. Flutter applies this file automatically.

# flutter_local_notifications saves scheduled reminders with Gson. R8 must keep
# generic type information, otherwise reminders cannot be restored after a
# phone restart ("Missing type parameter").
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep class com.dexterous.** { *; }

# Crash reports (Firebase Crashlytics). Each release build uploads its R8
# mapping file (Crashlytics Gradle plugin), so the console shows exact
# Java/Kotlin stack traces; R8 must keep the line numbers for that.
-keepattributes SourceFile,LineNumberTable
