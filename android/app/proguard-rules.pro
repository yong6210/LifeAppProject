# flutter_local_notifications 17.2.4 reads persisted notification lists with
# Gson TypeToken. R8 must retain its generic signature, including anonymous
# subclasses, when an update/reboot receiver restores notifications.
# https://google.github.io/gson/Troubleshooting.html#illegalstateexception-typetoken-must-be-created-with-a-type-argument
-keepattributes Signature
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
