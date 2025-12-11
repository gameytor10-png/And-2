Andamion Tracker - Proyecto Flutter (listo para construir APK)
=============================================================

Contenido:
- lib/main.dart      -> Código principal de la app (sqflite + export CSV + ajustes)
- pubspec.yaml       -> Dependencias
- README.md          -> Este archivo

Pasos para generar el APK (en tu máquina con Flutter instalado):
1) Extrae este ZIP.
2) Desde la carpeta del proyecto ejecuta:
   flutter pub get
   flutter run            # para probar en emulador/dispositivo en modo debug
   flutter build apk --release
3) El APK se generará en: build/app/outputs/flutter-apk/app-release.apk

NOTAS IMPORTANTES:
- La app guarda datos en una base de datos SQLite local (sqflite).
- La exportación CSV guardará el archivo en el almacenamiento externo o en el directorio de la aplicación dependiendo del dispositivo.
- Si deseas que yo también prepare un flujo de CI (GitHub Actions) que compile el APK automáticamente cuando subas el proyecto a GitHub, puedo añadir el archivo .github/workflows/build.yml al proyecto.
- No puedo compilar el APK por ti desde este entorno. Te preparo todo lo demás para que solo tengas que descargar y ejecutar los comandos de Flutter en tu máquina, o subir a GitHub para que un CI compile el APK.
