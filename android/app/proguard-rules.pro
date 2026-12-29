# Flutter embedding & plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.android.FlutterActivity { *; }
-keep class io.flutter.embedding.engine.FlutterJNI { *; }
-keep class io.flutter.embedding.engine.loader.** { *; }
-keep class io.flutter.plugins.** { *; }

# Native Home Screen Widgets & HomeWidget background receivers
-keep class com.todone.habit.** { *; }
-keep class es.antonborri.home_widget.** { *; }

# Flutter Local Notifications & Gson reflection models (prevents R8 stripping scheduled alarm models)
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
-keep class com.google.gson.** { *; }
-keep class * implements com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer

# Optional Flutter Play Core deferred-component references & annotations
-dontwarn com.google.android.play.core.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
