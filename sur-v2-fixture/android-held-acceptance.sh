#!/usr/bin/env bash
# Synthetic data on disposable Android emulator only. No account, case submission, AI or live traffic.
set -euo pipefail
mode="$1"; shift
tools=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
jar=$(find "$ANDROID_HOME/platforms" -mindepth 2 -maxdepth 2 -name android.jar | sort -V | tail -1)
test -s "$jar"
pkg=com.marcusdhaynes.proseu
cert=56b16630a60599976fa4b9e2927d5699b672c3355dd318c4b278838454836981
if [ "$mode" = prepare ]; then
  fixture="$1"; temp=$(mktemp -d); trap 'rm -rf "$temp"' EXIT
  mkdir -p "$temp/classes" "$temp/dex"
  cat > "$temp/AndroidManifest.xml" <<'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.marcusdhaynes.proseu.passiveacceptance">
<uses-sdk android:minSdkVersion="26" android:targetSdkVersion="35"/>
<application android:label="Synthetic ProSeU Acceptance"/>
<instrumentation android:name=".Acceptance" android:targetPackage="com.marcusdhaynes.proseu" android:functionalTest="true"/>
</manifest>
XML
  cat > "$temp/Acceptance.java" <<'JAVA'
package com.marcusdhaynes.proseu.passiveacceptance;
import android.app.*;
import android.content.*;
import android.os.*;
import android.view.*;
import android.webkit.*;
import java.util.concurrent.*;
public final class Acceptance extends Instrumentation {
 Bundle args;
 @Override public void onCreate(Bundle b){super.onCreate(b);args=b;start();}
 void req(boolean b,String why){if(!b)throw new AssertionError(why);}
 void log(String s){Bundle b=new Bundle();b.putString("stream","\nPROSEU TEST "+s+"\n");sendStatus(1,b);}
 WebView find(View v){if(v instanceof WebView)return (WebView)v;if(v instanceof ViewGroup){ViewGroup g=(ViewGroup)v;for(int i=0;i<g.getChildCount();i++){WebView w=find(g.getChildAt(i));if(w!=null)return w;}}return null;}
 String js(WebView w,String s)throws Exception{CompletableFuture<String> f=new CompletableFuture<>();runOnMainSync(()->w.evaluateJavascript(s,f::complete));return f.get(15,TimeUnit.SECONDS);}
 void yes(WebView w,String s,String label)throws Exception{req("true".equals(js(w,s)),label);}
 void waitJS(WebView w,String s,String label)throws Exception{
  long deadline=SystemClock.elapsedRealtime()+90000;String v="";
  while(SystemClock.elapsedRealtime()<deadline){try{v=js(w,s);if("true".equals(v))return;}catch(TimeoutException ignored){}Thread.sleep(400);}
  throw new AssertionError(label+" last="+v);
 }
 @Override public void onStart(){Bundle result=new Bundle();try{
  Context c=getTargetContext();String mode=args.getString("mode","");
  try(java.net.Socket external=new java.net.Socket()){external.connect(new java.net.InetSocketAddress("1.1.1.1",443),1500);throw new AssertionError("External route available");}catch(java.io.IOException expected){log("external TCP unavailable");}
  Intent launch=c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());req(launch!=null,"missing launch");launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
  final Activity a=startActivitySync(launch);waitForIdleSync();
  final WebView[] ref={null};for(int n=0;n<80&&ref[0]==null;n++){runOnMainSync(()->ref[0]=find(a.getWindow().getDecorView()));Thread.sleep(250);}
  WebView w=ref[0];req(w!=null,"missing actual Tauri WebView");
  waitJS(w,"(()=>{let t=(document.body?.innerText||'').toLowerCase();return (t.includes('analyse situation')||t.includes('analyze situation'))&&t.includes('build a case file')&&t.includes('catalogue of law')})()","offline legal hub did not render");
  String origin=new org.json.JSONArray("["+js(w,"location.origin")+"]").getString(0);
  req(origin.matches("https?://(?:tauri|localhost)(?:\\.localhost)?(?::[0-9]+)?")||origin.equals("tauri://localhost"),"unexpected actual origin "+origin);
  log("ORIGIN="+origin);log("hub actions Analyze Situation / Build A Case File / Catalogue of Law visible");
  if(mode.equals("seed")){
    yes(w,"(()=>{localStorage.setItem('proseu:qualification:fixture','synthetic legal workspace marker; no real case');return true})()","seed localStorage");
    js(w,"window.__pSeed=null;new Promise((ok,bad)=>{const r=indexedDB.open('proseu-qualification-fixture',1);r.onupgradeneeded=()=>r.result.createObjectStore('proof');r.onerror=()=>bad(r.error);r.onsuccess=()=>{let db=r.result,tx=db.transaction('proof','readwrite');tx.objectStore('proof').put('SYNTHETIC ONLY','marker');tx.oncomplete=()=>{db.close();ok()};tx.onerror=()=>bad(tx.error)}}).then(()=>window.__pSeed=true).catch(()=>window.__pSeed=false);true");
    waitJS(w,"window.__pSeed===true","synthetic IDB stored");
    yes(w,"(()=>{if(document.documentElement.classList.contains('dark'))return true;let b=document.querySelector('button:has(svg.lucide-sun)');if(!b)return false;b.click();return true})()","actual theme control");
    waitJS(w,"localStorage.getItem('theme')==='dark'&&document.documentElement.classList.contains('dark')","app theme persisted");
  }else{
    req(origin.equals(args.getString("expectedOrigin")),"origin changed on update");
    yes(w,"localStorage.getItem('proseu:qualification:fixture')==='synthetic legal workspace marker; no real case'","synthetic local data lost");
    waitJS(w,"localStorage.getItem('theme')==='dark'&&document.documentElement.classList.contains('dark')","app theme lost");
    js(w,"window.__pRead=null;new Promise((ok,bad)=>{const r=indexedDB.open('proseu-qualification-fixture',1);r.onupgradeneeded=()=>{r.transaction.abort();bad('recreated')};r.onerror=()=>bad(r.error);r.onsuccess=()=>{let db=r.result,q=db.transaction('proof','readonly').objectStore('proof').get('marker');q.onsuccess=()=>{db.close();ok(q.result)};q.onerror=()=>bad(q.error)}}).then(x=>window.__pRead=x).catch(()=>window.__pRead=false);true");
    waitJS(w,"window.__pRead==='SYNTHETIC ONLY'","retained exact IDB marker");
    log("actual same-origin theme + localStorage + IndexedDB retained");
  }
  // Production passive update is disabled, no storage, external URL or DOM mutation.
  yes(w,"localStorage.getItem('proseu:passive-display:v2')===null&&!document.documentElement.hasAttribute('data-proseu-passive-spacing')&&!document.documentElement.hasAttribute('data-proseu-passive-motion')","passive runtime must be dormant");
  yes(w,"(()=>{let a=[...document.querySelectorAll('a')].find(a=>a.innerText.toLowerCase().includes('build a case file')&&a.getClientRects().length);if(!a)return false;a.click();return true})()","open legal workspace without submission");
  waitJS(w,"location.hash.includes('/prepare/new')&&document.body.innerText.toLowerCase().includes('initialize case file')&&!!document.querySelector('input[name=caseTitle]')","actual case drafting form");
  yes(w,"(()=>{let e=document.querySelector('input[name=caseTitle]');let setter=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;setter.call(e,'SYNTHETIC TEST — NOT SUBMITTED');e.dispatchEvent(new Event('input',{bubbles:true}));return e.value==='SYNTHETIC TEST — NOT SUBMITTED'})()","offline synthetic draft field");
  log("actual case draft form opened; synthetic input typed only; never submitted");
  // Return to safe hub; no account, contact, legal service, or AI request.
  yes(w,"(()=>{location.hash='#/';return true})()","return hub");
  waitJS(w,"document.body.innerText.toLowerCase().includes('build a case file')","hub return");
  result.putString("stream","\nPASS PROSEU "+mode+"\n");finish(Activity.RESULT_OK,result);
 }catch(Throwable t){java.io.StringWriter sw=new java.io.StringWriter();t.printStackTrace(new java.io.PrintWriter(sw));result.putString("stream","\nFAIL PROSEU "+sw+"\n");finish(Activity.RESULT_CANCELED,result);}}
}
JAVA
  javac -source 8 -target 8 -classpath "$jar" -d "$temp/classes" "$temp/Acceptance.java"
  (cd "$temp/classes" && jar cf "$temp/classes.jar" .)
  "$tools/d8" --min-api 26 --lib "$jar" --output "$temp/dex" "$temp/classes.jar"
  "$tools/aapt2" link -o "$temp/fixture.apk" --manifest "$temp/AndroidManifest.xml" -I "$jar"
  (cd "$temp/dex" && zip -q "$temp/fixture.apk" classes.dex)
  "$tools/zipalign" -f -p 4 "$temp/fixture.apk" "$temp/aligned.apk"
  "$tools/apksigner" sign --ks "$KEYSTORE" --ks-key-alias "$KEY_ALIAS" --ks-pass env:KEYSTORE_PASSWORD --key-pass env:KEY_PASSWORD --out "$fixture" "$temp/aligned.apk"
  "$tools/apksigner" verify --print-certs "$fixture" | grep -qi "$cert"
  exit
fi
test "$mode" = run && test "$(adb shell getprop ro.kernel.qemu|tr -d '\r')" = 1
old="$1"; new="$2"; fixture="$3"
test "$(stat -c %s "$old")" = 7575802
echo "8ab380ca7d26f3848a741ffb3f6351cc6549dddb0e6a873d488a905e640c0538  $old"|sha256sum -c -
for apk in "$old" "$new" "$fixture"; do
  "$tools/apksigner" verify --verbose --print-certs "$apk" | tee "$RUNNER_TEMP/cert-proof.txt"
  grep -Fqi "certificate SHA-256 digest: $cert" "$RUNNER_TEMP/cert-proof.txt"
  grep -Eq 'Verified using v2 scheme.*: true' "$RUNNER_TEMP/cert-proof.txt"
  grep -Eq 'Verified using v3 scheme.*: true' "$RUNNER_TEMP/cert-proof.txt"
done
badging(){ "$tools/aapt" dump badging "$1"|sed -n '1p'; }
oldb=$(badging "$old");newb=$(badging "$new");echo "$oldb";echo "$newb"
grep -Fq "name='$pkg'" <<<"$oldb";grep -Fq "name='$pkg'" <<<"$newb"
oldcode=$(sed -n "s/.*versionCode='\([^']*\)'.*/\1/p" <<<"$oldb")
newcode=$(sed -n "s/.*versionCode='\([^']*\)'.*/\1/p" <<<"$newb")
test "$newcode" -gt "$oldcode"
api=$(adb shell getprop ro.build.version.sdk |tr -d '\r'); proof="$RUNNER_TEMP/proseu-proof/api-$api";mkdir -p "$proof"
abis=$(adb shell getprop ro.product.cpu.abilist|tr -d '\r');echo "Actual emulator ABI $abis";[[ ",$abis," == *,arm64-v8a,* ]] || { echo 'No ARM64 translation; cannot test exact official native release';exit 1;}
# Some API36 Google APIs AVDs announce boot completion before telephony
# service registration. A missing phone command is not an offline proof:
# require airplane ON, Wi-Fi OFF, connectivity service present, and no
# active default route twice, with actual external TCP denial in each app probe.
stable=0
for i in {1..45};do
  adb shell cmd connectivity airplane-mode enable >/dev/null 2>&1 || true
  adb shell svc wifi disable >/dev/null 2>&1 || true
  adb shell svc data disable >/dev/null 2>&1 || true
  airplane=$(adb shell settings get global airplane_mode_on 2>/dev/null|tr -d '\r' || true)
  wifi=$(adb shell settings get global wifi_on 2>/dev/null|tr -d '\r' || true)
  adb shell dumpsys connectivity >"$proof/connectivity.txt" 2>&1 || true
  if [ "$airplane" = 1 ] && [ "$wifi" = 0 ] && grep -Eiq 'Active default network: (none|null)' "$proof/connectivity.txt"; then
    stable=$((stable+1));[ "$stable" -ge 2 ] && break
  else stable=0;fi
  sleep 2
done
test "$stable" -ge 2 || { echo 'Actual offline state not established; refusing app launch';exit 1; }
grep -Ei 'Active default network: (none|null)' "$proof/connectivity.txt"
# Only the disposable emulator. Dismiss unrelated launcher ANR before the test.
adb shell am force-stop com.google.android.apps.nexuslauncher || true
adb uninstall com.marcusdhaynes.proseu.passiveacceptance >/dev/null 2>&1 || true
adb uninstall "$pkg" >/dev/null 2>&1 || true
adb install "$old";adb install "$fixture"
adb shell dumpsys package "$pkg" |grep 'primaryCpuAbi=arm64-v8a'
runner=com.marcusdhaynes.proseu.passiveacceptance/.Acceptance
first=$(adb shell dumpsys package "$pkg"|sed -n 's/^[[:space:]]*firstInstallTime=//p'|head -1|tr -d '\r');test -n "$first"
adb shell am instrument -w -e mode seed "$runner" |tee "$proof/seed.txt"
grep -Fq 'PASS PROSEU seed' "$proof/seed.txt"
origin=$(sed -n 's/.*PROSEU TEST ORIGIN=//p' "$proof/seed.txt"|tr -d '\r'|sort -u);test -n "$origin"
adb shell am force-stop "$pkg"
adb shell am instrument -w -e mode reopen -e expectedOrigin "$origin" "$runner"|tee "$proof/reopen.txt"
grep -Fq 'PASS PROSEU reopen' "$proof/reopen.txt"
adb shell am force-stop "$pkg"
adb install -r "$new";after=$(adb shell dumpsys package "$pkg"|sed -n 's/^[[:space:]]*firstInstallTime=//p'|head -1|tr -d '\r')
test "$first" = "$after"
adb shell dumpsys package "$pkg"|grep "versionCode=$newcode"
adb shell am instrument -w -e mode upgrade -e expectedOrigin "$origin" "$runner"|tee "$proof/upgrade.txt"
grep -Fq 'PASS PROSEU upgrade' "$proof/upgrade.txt"
adb shell am force-stop "$pkg"
adb shell am instrument -w -e mode upgrade -e expectedOrigin "$origin" "$runner"|tee "$proof/reopen-successor.txt"
grep -Fq 'PASS PROSEU upgrade' "$proof/reopen-successor.txt"
adb shell dumpsys connectivity > "$proof/connectivity-final.txt";grep -Ei 'Active default network: (none|null)' "$proof/connectivity-final.txt"
adb exec-out screencap -p > "$proof/dashboard.png"
echo "PASS exact official APK to same-cert successor, retained firstInstallTime and actual offline workspace/storage"
