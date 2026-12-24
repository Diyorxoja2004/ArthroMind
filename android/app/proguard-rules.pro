# ============================================================
# Google ML Kit
# ============================================================

# google_mlkit_text_recognition pluginida ixtiyoriy ravishda
# Chinese, Japanese, Korean va Devanagari recognizerlari mavjud.
# Ilova faqat Latin recognizerdan foydalanganda bu klasslar
# dependency ichida bo‘lmasligi mumkin.

-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit klasslarini R8 tomonidan noto‘g‘ri olib tashlanishidan saqlaydi.
-keep class com.google.mlkit.** { *; }
-keep interface com.google.mlkit.** { *; }

# Flutter plugin klasslarini saqlash.
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**