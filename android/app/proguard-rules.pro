# Keep ML Kit ComponentRegistrars constructors and members under R8 full mode
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }

# Keep CameraX providers, quirks, and view classes
-keep class androidx.camera.** { *; }

# Keep YLicence Android activities and receivers
-keep class com.fouassi.ylicence.** { *; }
