# The screening service, the tile and the receiver are only ever referenced
# from AndroidManifest.xml. AGP keeps manifest-declared classes, but their
# framework callbacks are worth pinning explicitly.
-keep class com.example.silent_caller.** { *; }

# Flutter engine and plugin registration go through reflection.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# flutter_contacts talks to the platform over reflected model classes.
-keep class co.quis.flutter_contacts.** { *; }
