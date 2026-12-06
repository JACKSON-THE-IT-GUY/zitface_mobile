# Flutter's Gradle plugin supplies the engine rules. Keep Play Core deferred
# component classes referenced by the engine from failing R8.
-dontwarn com.google.android.play.core.**
