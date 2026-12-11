# Keep kotlinx.serialization generated serializers for protocol types
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt

-keepclassmembers class kotlinx.serialization.json.** {
    *** Companion;
}
-keepclasseswithmembers class kotlinx.serialization.json.** {
    kotlinx.serialization.KSerializer serializer(...);
}
-keep,includedescriptorclasses class edu.umn.irm.rapidcompanion.protocol.**$$serializer { *; }
-keepclassmembers class edu.umn.irm.rapidcompanion.protocol.** {
    *** Companion;
}
-keepclasseswithmembers class edu.umn.irm.rapidcompanion.protocol.** {
    kotlinx.serialization.KSerializer serializer(...);
}
