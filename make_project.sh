#!/bin/bash
# Gera o projeto Android a partir do index.html (na mesma pasta deste script)
set -e
ROOT="$(pwd)"
P="$ROOT/TheCavesVR"
mkdir -p "$P"

cat > "$P/.gitignore" <<'__FIM_0__'
.gradle/
build/
local.properties
.idea/
*.iml
*.jks
__FIM_0__

cat > "$P/build.gradle" <<'__FIM_1__'
plugins { id 'com.android.application' version '8.5.2' apply false }
__FIM_1__

cat > "$P/gradle.properties" <<'__FIM_2__'
org.gradle.jvmargs=-Xmx2g
android.useAndroidX=true
android.nonTransitiveRClass=true
__FIM_2__

cat > "$P/settings.gradle" <<'__FIM_3__'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS); repositories { google(); mavenCentral() } }
rootProject.name = "TheCavesVR"
include ":app"
__FIM_3__
mkdir -p "$P/app"
cat > "$P/app/build.gradle" <<'__FIM_4__'
plugins { id 'com.android.application' }

android {
    namespace 'com.gilla.thecavesvr'
    compileSdk 34

    defaultConfig {
        applicationId "com.gilla.thecavesvr"
        minSdk 26
        targetSdk 34
        versionCode 1
        versionName "1.0"
    }
    buildTypes {
        release {
            minifyEnabled false
            // Para publicar: configure signingConfigs (veja README)
        }
    }
    compileOptions {
        sourceCompatibility JavaVersion.VERSION_17
        targetCompatibility JavaVersion.VERSION_17
    }
    // Não comprimir os assets (o HTML tem ~650 KB; carrega mais rápido)
    androidResources { noCompress 'html', 'js' }
}

dependencies {
    implementation 'androidx.webkit:webkit:1.11.0'
    implementation 'androidx.appcompat:appcompat:1.7.0'
}
__FIM_4__
mkdir -p "$P/app"
cat > "$P/app/proguard-rules.pro" <<'__FIM_5__'

__FIM_5__
mkdir -p "$P/app/src/main"
cat > "$P/app/src/main/AndroidManifest.xml" <<'__FIM_6__'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.VIBRATE" />
    <uses-permission android:name="android.permission.WAKE_LOCK" />

    <uses-feature android:name="android.hardware.sensor.gyroscope" android:required="false" />
    <uses-feature android:name="android.hardware.touchscreen" android:required="false" />

    <application
        android:allowBackup="false"
        android:icon="@mipmap/ic_launcher"
        android:label="@string/app_name"
        android:theme="@style/Theme.Game"
        android:hardwareAccelerated="true"
        android:usesCleartextTraffic="false">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:screenOrientation="sensorLandscape"
            android:configChanges="orientation|screenSize|smallestScreenSize|screenLayout|keyboard|keyboardHidden|uiMode|density"
            android:launchMode="singleTask">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
__FIM_6__
mkdir -p "$P/app/src/main/java/com/gilla/thecavesvr"
cat > "$P/app/src/main/java/com/gilla/thecavesvr/MainActivity.java" <<'__FIM_7__'
package com.gilla.thecavesvr;

import android.annotation.SuppressLint;
import android.os.Bundle;
import android.view.View;
import android.view.WindowManager;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import androidx.webkit.WebViewAssetLoader;

import java.io.IOException;
import java.io.InputStream;

public class MainActivity extends AppCompatActivity {

    private static final String START_URL =
            "https://appassets.androidplatform.net/assets/www/index.html";

    private WebView web;
    private WebViewAssetLoader assetLoader;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);

        assetLoader = new WebViewAssetLoader.Builder()
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this))
                .build();

        web = new WebView(this);
        web.setBackgroundColor(0xFF0B0E14);
        setContentView(web);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);                    // localStorage (chapéu, FOV)
        s.setMediaPlaybackRequiresUserGesture(false);    // áudio WebAudio
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        s.setCacheMode(WebSettings.LOAD_DEFAULT);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setLongClickable(false);
        web.setOnLongClickListener(v -> true);
        web.setLayerType(View.LAYER_TYPE_HARDWARE, null);

        web.setWebChromeClient(new WebChromeClient());
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                WebResourceResponse local = assetLoader.shouldInterceptRequest(r.getUrl());
                if (local != null) return local;
                return offlineLib(r.getUrl().toString());
            }
        });

        web.loadUrl(START_URL);
    }

    /**
     * Se você colocar three.min.js / peerjs.min.js em app/src/main/assets/libs/,
     * as chamadas de CDN do HTML são servidas daqui (funciona offline).
     * Sem os arquivos, cai para a internet normalmente.
     */
    private WebResourceResponse offlineLib(String url) {
        String name = null;
        if (url.contains("three.js/r128/three.min.js")) name = "libs/three.min.js";
        else if (url.contains("peerjs@1.5.5/dist/peerjs.min.js")) name = "libs/peerjs.min.js";
        if (name == null) return null;
        try {
            InputStream in = getAssets().open(name);
            return new WebResourceResponse("application/javascript", "UTF-8", in);
        } catch (IOException e) {
            return null;
        }
    }

    private void hideSystemBars() {
        WindowInsetsControllerCompat c =
                WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView());
        c.setSystemBarsBehavior(WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
        c.hide(WindowInsetsCompat.Type.systemBars());
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) hideSystemBars();
    }

    @Override protected void onResume() { super.onResume(); web.onResume(); hideSystemBars(); }
    @Override protected void onPause()  { web.onPause(); super.onPause(); }

    @Override
    public void onBackPressed() {
        // Evita sair sem querer durante o jogo: minimiza em vez de fechar
        moveTaskToBack(true);
    }

    @Override
    protected void onDestroy() {
        if (web != null) { web.destroy(); web = null; }
        super.onDestroy();
    }
}
__FIM_7__
mkdir -p "$P/app/src/main/assets/libs"
cat > "$P/app/src/main/assets/libs/LEIA-ME.txt" <<'__FIM_8__'
OPCIONAL (modo offline): coloque aqui
  three.min.js   (three.js r128: https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js)
  peerjs.min.js  (https://unpkg.com/peerjs@1.5.5/dist/peerjs.min.js)
O app serve esses arquivos no lugar do CDN automaticamente. Multiplayer online ainda precisa de internet.
__FIM_8__
mkdir -p "$P/app/src/main/res/mipmap-anydpi-v26"
cat > "$P/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml" <<'__FIM_9__'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_bg"/>
    <foreground android:drawable="@drawable/ic_fg"/>
</adaptive-icon>
__FIM_9__
mkdir -p "$P/app/src/main/res/values"
cat > "$P/app/src/main/res/values/strings.xml" <<'__FIM_10__'
<resources><string name="app_name">The Caves VR</string></resources>
__FIM_10__
mkdir -p "$P/app/src/main/res/values"
cat > "$P/app/src/main/res/values/themes.xml" <<'__FIM_11__'
<resources>
    <style name="Theme.Game" parent="Theme.AppCompat.NoActionBar">
        <item name="android:windowBackground">@android:color/black</item>
        <item name="android:windowFullscreen">true</item>
        <item name="android:windowLayoutInDisplayCutoutMode">shortEdges</item>
        <item name="android:statusBarColor">@android:color/transparent</item>
        <item name="android:navigationBarColor">@android:color/transparent</item>
    </style>
</resources>
__FIM_11__
mkdir -p "$P/app/src/main/res/drawable"
cat > "$P/app/src/main/res/drawable/ic_bg.xml" <<'__FIM_12__'
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#0B0E14" android:pathData="M0,0h108v108h-108z"/>
</vector>
__FIM_12__
mkdir -p "$P/app/src/main/res/drawable"
cat > "$P/app/src/main/res/drawable/ic_fg.xml" <<'__FIM_13__'
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
    <path android:fillColor="#4FD1C5" android:pathData="M30,72 L30,52 Q54,22 78,52 L78,72 Z"/>
    <path android:fillColor="#0B0E14" android:pathData="M42,72 L42,56 Q54,40 66,56 L66,72 Z"/>
    <path android:fillColor="#F6AD55" android:pathData="M50,66 h8 v6 h-8z"/>
</vector>
__FIM_13__
mkdir -p "$P/gradle/wrapper"
cat > "$P/gradle/wrapper/gradle-wrapper.properties" <<'__FIM_14__'
distributionBase=GRADLE_USER_HOME
distributionPath=wrapper/dists
distributionUrl=https\://services.gradle.org/distributions/gradle-8.7-bin.zip
zipStoreBase=GRADLE_USER_HOME
zipStorePath=wrapper/dists
__FIM_14__
mkdir -p "$P/app/src/main/assets/www"
cp "$ROOT/index.html" "$P/app/src/main/assets/www/index.html"
echo "Projeto gerado em $P"
