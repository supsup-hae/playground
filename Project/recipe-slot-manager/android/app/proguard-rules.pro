# Release builds shrink and rename code with R8. ML Kit text recognition
# reaches its own classes through reflection and component registrars, which
# full-mode R8 can strip or rename; keep them as shipped.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_bundled_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_common.** { *; }
-dontwarn com.google.mlkit.**
