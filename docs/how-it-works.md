# How it works

Since v1.2.0 the module uses a **fabricated overlay**: a resource overlay that
has no APK and that Android's overlay manager builds and stores by itself.
It is the mechanism behind Android's dynamic colors. This page explains why
the module changed, what it does at boot, and how to check or undo it by hand.

## Why not mount an overlay APK

Up to v1.1.0 the module mounted a folder with an overlay APK over
`/odm/overlay`. That had two problems.

**Apps could see it.** A module that wants Instagram to read a mounted file has
to leave that mount in Instagram's namespace. Any app can read its own
`/proc/self/mountinfo`, and there it was, module path included:

```
overlay igamoled ... lowerdir=/data/adb/modules/instagram_amoled_black/overlay:/odm/overlay
```

**Kernels with SUSFS broke it.** With `CONFIG_KSU_SUSFS_SUS_MOUNT`, SUSFS 2.4.0
gives the mounts that KernelSU makes early in the boot an ID of 2000000000 or
more. In processes flagged as "umount modules" (the default for apps without
root), path lookups skip those mounts. The overlay was registered and enabled,
but Instagram got "No such file or directory" when it opened the APK, and
stayed gray.

| | v1.1.0: mounted APK | v1.2.0: fabricated overlay |
|---|---|---|
| Mounts | one overlayfs on `/odm/overlay` | none |
| Root path visible to Instagram | yes, in its mount table | none from this module |
| Works with SUSFS hiding mounts | no | yes |
| After a reboot | mounted again | checked, and created again if missing |
| Colors replaced | 23 | the same 23 |

## What the module does

1. `scripts/build.py` turns `overlay/res/values*/colors.xml` into `colors.xml`,
   the input format of `cmd overlay fabricate`:

   ```xml
   <overlay>
     <item target="color/camera_settings_background" value="0xff000000"/>
     <item target="color/igds_elevated_background" value="0xff0a0a0a" config="night"/>
   </overlay>
   ```

2. `service.sh` waits for `sys.boot_completed` and runs `overlay.sh`.
3. `overlay.sh` creates the overlay if it is missing or `colors.xml` changed
   (it keeps a checksum in `applied`), enables it if it is off, and writes the
   result to `overlay.log`. Android can keep fabricated overlays across
   reboots, but the module does not rely on it: in the reboot that completed
   the update to v1.2.0 the overlay was gone on both test phones, and this step
   created it again right after boot.
4. Android maps the overlay to Instagram by resource name, and loads it in
   Instagram's process from `/data/resource-cache`.

The overlay is `com.android.shell:IgBlack`. The owner is not a choice: the
command always registers overlays as `com.android.shell`. That package is
preinstalled, which is what lets the overlay replace resources of an app that
declares no `<overlayable>`.

### Two traps of `cmd overlay fabricate --file`

Both make the command fail, the second one without any message:

- Every `<item>` has to be self-closed (`<item ... />`). With `</item>` the
  answer is `Error: item tag must be empty`.
- `system_server` opens the file, not the shell. SELinux does not let it open
  files with the label of `/data/local/tmp`, and it cannot enter `/data/adb`.
  `overlay.sh` makes a temporary copy, labels that copy
  `resourcecache_data_file`, and deletes it afterwards. No SELinux rule is
  changed.

## What Instagram can still notice

- `ApplicationInfo.overlayPaths` and the process's memory map show a file such
  as `/data/resource-cache/com.android.shell-IgBlack-XXXX.frro`. It says that
  a color overlay is applied. It is not a mount and has no root path, but
  `cmd overlay fabricate` only works as root, so it is not proof of a stock
  phone either.
- **Other modules.** Anything else that mounts files (patched apps, camera or
  audio modules) may still be listed in the mount table of every app. This
  module neither adds to that nor hides it.

To see what an app without root can read, run this from a computer:

```sh
adb shell 'grep -E "/adb/|/data/adb| KSU " /proc/self/mountinfo'
```

## Checking it

Open Instagram and press the module's **Action** button, or run as root:

```sh
cmd overlay list com.instagram.android
cmd overlay dump com.android.shell:IgBlack
grep IgBlack /proc/$(pidof com.instagram.android)/maps
```

| Symptom | Meaning |
|---|---|
| `[x] com.android.shell:IgBlack` | Enabled |
| `[ ]` | Disabled; the module enables it at the next boot |
| `---` | Not usable now, normally because Instagram is not installed |
| Not listed | Never created: see `overlay.log`, and `logcat` for `System.err` |
| Enabled, but not in `maps` | Force-stop Instagram and open it again |
| A color missing in `dump` | Instagram renamed that resource |

## Undoing it

- **Turn it off now:** `cmd overlay disable --user 0 com.android.shell:IgBlack`.
  With the module enabled it comes back at the next boot, so disable the module
  too if you want it to stay off.
- **Disabling only the module** may not turn the overlay off, because Android
  can keep it.
- **Remove it:** uninstall the module and reboot. Android has no command to
  delete a fabricated overlay, so `uninstall.sh` deletes its files from
  `/data/resource-cache` early in that boot, before the overlay manager reads
  the folder. This step is covered by the host tests, not yet by a real
  uninstall on a phone.
