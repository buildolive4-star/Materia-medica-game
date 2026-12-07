# Materia Medica – Level 01 / Zone 01 (Godot 4.3 + Cloudinary)

## 1. GitHub se Android APK Kaise Banayein
1. Is project ko apne GitHub repository par push karein (`main` branch).
2. GitHub par **Actions** tab kholein — `Build Godot 4.3 Android APK` workflow automatically chalega.
3. Build complete hone par **Releases** ya **Artifacts** se `MateriaMedica_Zone01.apk` download karke phone par install karein.

## 2. Mobile Controls & Zone 01 Test
- **GL Compatibility** renderer + Sensor Landscape mode enabled hai taaki har Android phone par bright colors aur smooth FPS mile.
- Left thumbstick se move karein, right screen swipe se camera ghumayein, **JUMP** aur **INTERACT** buttons use karein.
- **Village Square** -> **Rishi Vedant (Ashram)** -> **Knowledge House Scroll (Aconitum Napellus)** -> **Ancient Temple + Bell** explore karein.

## 3. Cloudinary `.glb` Links Kaise Lagayein
1. Optimized `.glb` files Cloudinary par `Resource Type = raw` ke saath upload karein.
2. Direct `https://res.cloudinary.com/.../*.glb` URLs ko `godot_project/manifest/zone_01_manifest.json` mein har asset ke `"url"` field mein paste karein.
3. Push karte hi `AssetManager.gd` `.glb` models download karke placeholders ko replace kar dega.
