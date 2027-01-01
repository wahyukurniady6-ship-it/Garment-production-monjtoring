# Firebase configuration for standalone Inline QC

The standalone Android application uses this Android application ID:

`com.wahyukurniady.garmentinlineqc`

To build the APK while keeping the same Firebase backend as Garment Production Monitoring:

1. Open the Firebase project currently used by Garment Production Monitoring.
2. Open Project settings (gear icon) -> General -> Your apps.
3. Select Add app -> Android.
4. Enter Android package name exactly: `com.wahyukurniady.garmentinlineqc`.
5. Register the app. The app nickname can be `Garment Inline QC Inspection`.
6. Download the new `google-services.json` file for this Android app.
7. Add that file to this repository/branch at:
   `firebase/inline-qc-google-services.json`
8. Run the GitHub Actions workflow named **Build Garment Inline QC Inspection APK** using **Run workflow**.

Do not reuse the production app's google-services.json unchanged: it is registered for a different Android package name.

The standalone QC app checks the Firestore `users/{uid}` profile and permits only active users whose role is `qc` or `admin`. Inspection records continue to use the `inline_qc_inspections` collection.
