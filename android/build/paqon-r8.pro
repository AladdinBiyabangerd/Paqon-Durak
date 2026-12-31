# JNI, Godot's method registry and the activity's plugin entry points.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,SourceFile,LineNumberTable
-keep class org.godotengine.godot.** { *; }
-keep class com.godot.game.** { *; }
-keep class az.paqon.durak.** { *; }
-keepclasseswithmembernames,includedescriptorclasses class * { native <methods>; }

# Preserve runtime-discovered Firebase components and SDK callback interfaces.
# SDK consumer rules still apply to their internal implementations.
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class * extends com.google.firebase.messaging.FirebaseMessagingService { *; }
-keep public class com.google.android.gms.ads.** { *; }
-keep public class com.android.billingclient.api.** { public *; }
