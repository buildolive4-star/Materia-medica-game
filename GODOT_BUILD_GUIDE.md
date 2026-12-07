# Materia Medica – Level 01 / Zone 01 (Godot 4.3 + Firebase + Cloudinary)

## 1. GitHub se Android APK Kaise Banayein
1. Is project ko apne GitHub repository par push karein (`main` branch).
2. GitHub par **Actions** tab kholein — `Build Godot 4.3 Android APK` workflow automatically chalega.
3. Build complete hone par **Releases** ya **Artifacts** se `MateriaMedica_Zone01.apk` download karke phone par install karein.

## 2. Zone 01 Playable Test Checklist (Abhi Greybox 3D ke saath Ready)
- **Aryaveer** Main Village Gate par spawn hoga.
- Left thumbstick se chalna/daudna, right screen drag se camera ghumana, **JUMP** aur **Interact** buttons test karein.
- **Village Square** -> **Rishi Vedant (Ashram)** -> **Knowledge House Scroll (Aconitum Napellus)** -> **Ancient Temple + Bell** -> **Chandrapal** & **Village Guard** explore karein.

## 3. Cloudinary `.glb` Links Kaise Lagayein
1. Blender/Meshy se optimized `.glb` files Cloudinary par `Resource Type = raw` ke saath upload karein.
2. Direct `https://res.cloudinary.com/.../*.glb` URLs ko `godot_project/manifest/zone_01_manifest.json` mein har asset ke `"url"` field mein paste karein.
3. Dobara GitHub par push karte hi ya app launch hote hi `AssetManager.gd` `.glb` models download karke placeholders ko replace kar dega.

## 4. Firebase ("fb") Sync Kaise Chalu Karein
1. Firebase Console mein **Email/Password Authentication** aur **Cloud Firestore** enable karein.
2. `firebase/firestore.rules` deploy karein.
3. `godot_project/config/firebase_config.json` mein apna `project_id` aur `web_api_key` daalein.
