# Keep Gson TypeToken & generic signatures required by flutter_local_notifications scheduled alarms
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses

-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keep public class * implements java.lang.reflect.Type
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Keep sherpa_onnx native bindings cleanly
-keep class com.k2fsa.sherpa.onnx.** { *; }
