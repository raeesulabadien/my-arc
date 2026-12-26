# Flutter wrapper & JNI
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# My Arc Activity & 6 Native Home-Screen AppWidget Receivers
-keep class com.myarc.my_arc.** { *; }
-keep class es.antonborri.home_widget.** { *; }

# Flutter Local Notifications + Gson reflection models
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepclasseswithmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}

# Google Play Services / Native Google Sign-In
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.android.gms.**
-dontwarn com.google.errorprone.annotations.**

# Flutter deferred components reference Play Core (unused in this app)
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.android.FlutterPlayStoreSplitApplication
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
