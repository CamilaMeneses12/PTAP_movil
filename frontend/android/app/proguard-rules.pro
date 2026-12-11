# Reglas para la versión final (release), que reduce el código con R8.

# Clases opcionales que referencia ML Kit (alfabetos que la app no usa): no vienen en la
# app y R8 no debe exigirlas.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# TensorFlow Lite (lector de medidores) se carga desde código nativo: R8 no debe quitarlo
# ni renombrarlo.
-keep class org.tensorflow.** { *; }
-dontwarn org.tensorflow.**

# ML Kit (lector de texto de la cámara) crea estas clases por reflexión. La regla que trae la
# librería no conserva el constructor y R8 lo quita: sin esto, el OCR falla solo en release.
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
