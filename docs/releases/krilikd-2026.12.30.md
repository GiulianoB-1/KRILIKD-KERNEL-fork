<p align="center">
  <img src="https://raw.githubusercontent.com/krilikd-factory/KRILIKD-kernel/main/docs/assets/banner.png" alt="KRILIKD Kernel" width="90%">
</p>

<p align="center">
  <b>🇬🇧 <a href="#-english">English</a></b> · <b>🇷🇺 <a href="#-русский">Русский</a></b>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/KernelSU_Next-v3.4.2_·_33778-16a34a?style=for-the-badge" alt="KernelSU-Next 33778">
  <img src="https://img.shields.io/badge/SUSFS-v2.4.0-0f766e?style=for-the-badge" alt="SUSFS">
  <img src="https://img.shields.io/badge/NoMount-v2.4.1_·_902-7c3aed?style=for-the-badge" alt="NoMount v2.4.1 build 902">
  <img src="https://img.shields.io/badge/FAIR-6.12.69-e11d48?style=for-the-badge" alt="FAIR scheduler on 6.12.69">
  <img src="https://img.shields.io/badge/EXEC_GATE-KriZygisk-0ea5e9?style=for-the-badge" alt="Exec gate">
  <img src="https://img.shields.io/badge/PAGE_SIZE-4K-f59e0b?style=for-the-badge" alt="4K">
</p>

---

## 🇬🇧 English

### ⚡ KRILIKD — the `su` fix in KernelSU-Next, small optimizations on 6.6 and 6.1

GKI kernels for **OnePlus**, built with **KernelSU-Next**, **SUSFS** and the **KRILIKD exec gate**, made to work together with [AutoSystemBoost](https://github.com/krilikd-factory/AutoSystemBoost) and [KriZygisk](https://github.com/krilikd-factory/KriZygisk).

**New** since [krilikd-2026.12.29](https://github.com/krilikd-factory/KRILIKD-kernel/releases/tag/krilikd-2026.12.29) (the full list with commits is in the table below):

- **The `su` call is handled more safely (KernelSU-Next `33778`, SUSFS `b98fcee`).** The path of the program is now replaced only after root has really been granted: before, a refused request already carried the replaced path. The root log entry is written in both cases, and an empty argument list no longer reaches the log code.
- **The manager** opens the WebUI of modules in a reworked way (upstream). Install the manager from this release.
- **NoMount `v2.4.1`, build 902 (`06869b2`)**, up from 900: the lock and the switch are set up when NoMount starts, and kernels without some file attribute fields are supported. Install the NoMount module from this release together with the kernel.
- **6.6 and 6.1 get two small optimizations the 6.12 kernels already have** (Ace 6, OnePlus 12, 13R, Ace 5): writes under 64 bytes to sysfs and cgroup files no longer allocate memory, and RCU grace-period workers are not tied to one CPU. No setting, no change for vendor modules. The gain is small and has not been measured on a phone.

Everything else is the same as the previous release: FAIR on `6.12.69`, SUSFS v2.4.0, the exec gate, VPN Hide and the rest.

<!-- krilikd:changes:en -->

### 📱 Builds

| Device | Kernel | Status |
|---|---|---|
| **OnePlus 15 / 15R** | `6.12.69-android16` (2026-03), **+ FAIR** | 🧪 built in CI — the previous release with the same scheduler boots on the author's OnePlus 15 |
| **OnePlus 15R / Ace 6T** | `6.12.38-android16` (2025-09), BORE + ADIOS | 🧪 built in CI — check that it boots on yours |
| **Ace 6** | `6.6.118-android15` (2026-01) | 🧪 built in CI — earlier 6.6.118 builds booted on an Ace 6 with Android 17 (user logs 02–06.12) |
| **OnePlus 12** | `6.1.157-android14` (2025-12), AOSP GKI | 🧪 built in CI, not confirmed on a device. **OnePlus 12 only**: does not boot on Ace 5 / 13R |
| **OnePlus 12** | `6.1.157-android14` (2025-12), **OnePlus source** (13R branch, same board) | 🧪 built in CI, **not tried on a OnePlus 12** — the second option if the GKI build above does not suit it |
| **OnePlus 13R** | `6.1.157-android14` (2025-12), OnePlus source | 🧪 built in CI with the 13R boot fix; the previous release boots on a OnePlus 13R (user log) |
| **OnePlus Ace 5** | `6.1.157-android14` (2025-12), OnePlus source (13R branch) | 🧪 built in CI, not confirmed on a phone yet |
| **OnePlus 15R — No Root** | `6.12.69-android16` (2026-03), no root, **+ FAIR** | 🧪 built in CI — for Magisk: flash, then install Magisk |

### 🧩 What is inside

| | Feature | 6.12.69 · 6.12.38 | 6.6 | 6.1 OnePlus 12 (both) | 6.1 OnePlus 13R · Ace 5 | 6.12.69 No Root |
|---|---|:-:|:-:|:-:|:-:|:-:|
| 🔑 | **KernelSU-Next** v3.4.2 (version code 33778) | ✅ | ✅ | ✅ | ✅ | — (Magisk) |
| 🛡 | **SUSFS** v2.4.0 | ✅ | ✅ | ✅ | ✅ | — |
| 📂 | **NoMount** v2.4.1 (build 902) | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🕵️ | **VPN Hide** (built-in) · **Ptrace** and **Unicode** leak fixes | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🧱 | **Baseband Guard** — blocks unauthorized writes to critical partitions | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🌐 | **NET** — BBR, CAKE, IP sets, NAT, conntrack, WireGuard | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🧬 | **BTF / eBPF / FUSE-BPF** · **NTSync** · **DroidSpaces** containers | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🔌 | **USB Arsenal** — USB gadget and ISO/CD-ROM modes | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🚪 | **KRILIKD exec gate** | ✅ | ✅ | ✅ | ✅ | ✅ |
| ⚙️ | **BORE** scheduler + **ADIOS** I/O scheduler | ✅ | — | — | — | ✅ |
| 🏁 | **FAIR** (Sultan sched/fair + 16 ms PELT) | ✅ 6.12.69 · — 6.12.38 | — | — | — | ✅ |
| 🧮 | Small **kernfs** writes without allocation · unbound **RCU** workers | ✅ | ✅ 🆕 | ✅ 🆕 | ✅ 🆕 | ✅ |
| 🔋 | **Re-Kernel** · **ASB wakeup blocker** (empty by default) | ✅ | — | — | — | ✅ |
| ⚡ | **OPLUS SDP 900 mA** — USB data-port charging limit 500 → 900 mA | ✅ | — | — | — | ✅ |

### 📦 Files

| File | What it is |
|---|---|
| `6.12.69-…-KernelSU-Next-KRILIKD-AnyKernel3.zip` | Kernel for OnePlus 15 / 15R (with FAIR) |
| `6.12.38-…-KRILIKD-AnyKernel3.zip` | Kernel for OnePlus 15R / Ace 6T (firmware on 6.12.38) |
| `6.6.118-…-KRILIKD-AnyKernel3.zip` | Kernel for Ace 6 |
| `6.1.157-…-KernelSU-Next-KRILIKD-AnyKernel3.zip` | Kernel for **OnePlus 12 only**, AOSP GKI |
| `6.1.157-…-KernelSU-Next-OnePlus12-KRILIKD-AnyKernel3.zip` | Kernel for **OnePlus 12 only**, **from OnePlus sources** |
| `6.1.157-…-KernelSU-Next-OnePlus13R-KRILIKD-AnyKernel3.zip` | Kernel for **OnePlus 13R** (OnePlus source) |
| `6.1.157-…-KernelSU-Next-Ace5-KRILIKD-AnyKernel3.zip` | Kernel for **OnePlus Ace 5** (OnePlus source) |
| `6.12.69-…-NoRoot-KRILIKD-AnyKernel3.zip` | OnePlus 15R kernel **without root**, for Magisk (with FAIR) |
| `KernelSU_Next_v3.4.2-…_33778-release.apk` | KernelSU-Next manager, the same version code as the kernels (not for the No Root kernel) |
| `KernelSU_Next_v3.4.2-…-spoofed_33778-release.apk` | The same manager under another package name. Install **one** of the two |
| `NoMount-Metamodule-v2.4.1-….zip` | NoMount metamodule from the same commit as the kernels (install in the manager) |
| `VPNHide-Builtin-Module-v1.3.1-….zip` | Companion for the built-in VPN Hide (do **not** add `vpnhide-kmod` on top) |
| `SHA256SUMS.txt` | Checksums of every file above |

### 🛠 Install

1. **Back up your stock `boot` / `init_boot`** and keep a way to restore it (fastboot or a PC).
2. Check the kernel version: `uname -r` (Settings → About → kernel) on the stock kernel. On a phone with KRILIKD or another SUSFS kernel that string can be spoofed; `cat /proc/version` shows the real one. Whether KRILIKD already runs: `cat /sys/kernel/krilikd/caps` in a root shell (the file exists only on KRILIKD). The two 6.12 builds differ by sublevel, take the one that matches. On a **13R** take the `OnePlus13R` file, on an **Ace 5** the `Ace5` file, never a OnePlus 12 one. **On a OnePlus 12** start with the AOSP GKI file (no `OnePlus12` in the name); the `OnePlus12` file is the OnePlus-source build to try instead if that one does not suit the phone. Flash the AnyKernel3 ZIP for **your** device with a kernel flasher (Kernel Flasher, Horizon, or recovery) — see [installation](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/installation.md).
3. Reboot, install the **KernelSU-Next manager** from this release, then the **NoMount** and **VPN Hide** modules if you use them.
4. **No Root kernel (OnePlus 15R, Magisk):** flash the `NoRoot` ZIP the same way and reboot, then install or patch **Magisk** as usual. Do not install the KernelSU-Next manager for it.
5. For the exec gate: install **[KriZygisk](https://github.com/krilikd-factory/KriZygisk)** — it arms the gate on its own; nothing to configure.

> [!WARNING]
> A kernel is the lowest layer of the system. Flash only the build for your device and firmware branch, keep your stock image, and do not flash on a phone you cannot recover. All builds have been built and checked in CI; at publication none of them had been booted on a phone yet. The OnePlus 12 build from OnePlus sources has never been booted on a OnePlus 12 by anyone — treat it as a test.

### 🔗 Links

[Exec gate](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/krilikd-exec-gate.md) · [Features](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/features.md) · [Installation](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/installation.md) · [Telegram](https://t.me/KRILIKD)

---

## 🇷🇺 Русский

### ⚡ KRILIKD — исправление `su` в KernelSU-Next, мелкие оптимизации на 6.6 и 6.1

GKI-ядра для **OnePlus** с **KernelSU-Next**, **SUSFS** и **KRILIKD exec gate**, сделанные для совместной работы с [AutoSystemBoost](https://github.com/krilikd-factory/AutoSystemBoost) и [KriZygisk](https://github.com/krilikd-factory/KriZygisk).

**Новое** по сравнению с [krilikd-2026.12.29](https://github.com/krilikd-factory/KRILIKD-kernel/releases/tag/krilikd-2026.12.29) (полный список с коммитами — в таблице ниже):

- **Вызов `su` обрабатывается аккуратнее (KernelSU-Next `33778`, SUSFS `b98fcee`).** Путь программы теперь подменяется только после того, как root действительно выдан: раньше при отказе он уже был подменён. Запись в журнал root делается в обоих случаях, а пустой список аргументов больше не попадает в код журнала.
- **Менеджер** иначе открывает WebUI модулей (переработано в upstream). Ставьте менеджер из этого релиза.
- **NoMount `v2.4.1`, сборка 902 (`06869b2`)**, была 900: блокировка и переключатель создаются при запуске NoMount, поддержаны ядра без части полей атрибутов файла. Модуль NoMount ставьте из этого же релиза вместе с ядром.
- **Ядра 6.6 и 6.1 получили две мелкие оптимизации, которые уже есть в 6.12** (Ace 6, OnePlus 12, 13R, Ace 5): записи короче 64 байт в файлы sysfs и cgroup больше не выделяют память, а рабочие потоки RCU не привязаны к одному ядру процессора. Настроек нет, для вендорных модулей ничего не меняется. Выигрыш небольшой, на телефоне не измерялся.

Больше от прошлого релиза ничего не отличается: FAIR на `6.12.69`, SUSFS v2.4.0, exec gate, VPN Hide и остальное те же.

<!-- krilikd:changes:ru -->

### 📱 Сборки

| Устройство | Ядро | Статус |
|---|---|---|
| **OnePlus 15 / 15R** | `6.12.69-android16` (2026-03), **+ FAIR** | 🧪 собрано в CI — прошлый релиз с тем же планировщиком загружается на OnePlus 15 автора |
| **OnePlus 15R / Ace 6T** | `6.12.38-android16` (2025-09), BORE + ADIOS | 🧪 собрано в CI — загрузку проверьте у себя |
| **Ace 6** | `6.6.118-android15` (2026-01) | 🧪 собрано в CI — прошлые сборки 6.6.118 загружались на Ace 6 с Android 17 (логи пользователя 02–06.12) |
| **OnePlus 12** | `6.1.157-android14` (2025-12), AOSP GKI | 🧪 собрано в CI, на устройстве не подтверждено. **Только OnePlus 12**: на Ace 5 / 13R не загружается |
| **OnePlus 12** | `6.1.157-android14` (2025-12), **исходники OnePlus** (ветка 13R, тот же борт) | 🧪 собрано в CI, **на OnePlus 12 не пробовалось** — второй вариант, если GKI-сборка выше не подошла |
| **OnePlus 13R** | `6.1.157-android14` (2025-12), исходники OnePlus | 🧪 собрано в CI с исправлением загрузки 13R; прошлый релиз загружается на OnePlus 13R (лог пользователя) |
| **OnePlus Ace 5** | `6.1.157-android14` (2025-12), исходники OnePlus (ветка 13R) | 🧪 собрано в CI, на телефоне ещё не проверено |
| **OnePlus 15R — без root** | `6.12.69-android16` (2026-03), без root, **+ FAIR** | 🧪 собрано в CI — для Magisk: прошить ядро, затем поставить Magisk |

### 🧩 Что внутри

| | Функция | 6.12.69 · 6.12.38 | 6.6 | 6.1 OnePlus 12 (оба) | 6.1 OnePlus 13R · Ace 5 | 6.12.69 без root |
|---|---|:-:|:-:|:-:|:-:|:-:|
| 🔑 | **KernelSU-Next** v3.4.2 (version code 33778) | ✅ | ✅ | ✅ | ✅ | — (Magisk) |
| 🛡 | **SUSFS** v2.4.0 | ✅ | ✅ | ✅ | ✅ | — |
| 📂 | **NoMount** v2.4.1 (сборка 902) | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🕵️ | **VPN Hide** (встроенный) · исправления утечек **Ptrace** и **Unicode** | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🧱 | **Baseband Guard** — запрет несанкционированной записи в критичные разделы | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🌐 | **NET** — BBR, CAKE, IP sets, NAT, conntrack, WireGuard | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🧬 | **BTF / eBPF / FUSE-BPF** · **NTSync** · контейнеры **DroidSpaces** | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🔌 | **USB Arsenal** — режимы USB-гаджета и ISO/CD-ROM | ✅ | ✅ | ✅ | ✅ | ✅ |
| 🚪 | **KRILIKD exec gate** | ✅ | ✅ | ✅ | ✅ | ✅ |
| ⚙️ | Планировщик **BORE** + I/O-планировщик **ADIOS** | ✅ | — | — | — | ✅ |
| 🏁 | **FAIR** (Sultan sched/fair + PELT 16 мс) | ✅ 6.12.69 · — 6.12.38 | — | — | — | ✅ |
| 🧮 | Мелкие записи **kernfs** без выделения памяти · потоки **RCU** без привязки к ядру | ✅ | ✅ 🆕 | ✅ 🆕 | ✅ 🆕 | ✅ |
| 🔋 | **Re-Kernel** · **ASB wakeup blocker** (по умолчанию пустой) | ✅ | — | — | — | ✅ |
| ⚡ | **OPLUS SDP 900 mA** — лимит зарядки от USB-порта данных 500 → 900 мА | ✅ | — | — | — | ✅ |

### 📦 Файлы

| Файл | Что это |
|---|---|
| `6.12.69-…-KernelSU-Next-KRILIKD-AnyKernel3.zip` | Ядро для OnePlus 15 / 15R (с FAIR) |
| `6.12.38-…-KRILIKD-AnyKernel3.zip` | Ядро для OnePlus 15R / Ace 6T (прошивка на 6.12.38) |
| `6.6.118-…-KRILIKD-AnyKernel3.zip` | Ядро для Ace 6 |
| `6.1.157-…-KernelSU-Next-KRILIKD-AnyKernel3.zip` | Ядро **только для OnePlus 12**, AOSP GKI |
| `6.1.157-…-KernelSU-Next-OnePlus12-KRILIKD-AnyKernel3.zip` | Ядро **только для OnePlus 12**, **из исходников OnePlus** |
| `6.1.157-…-KernelSU-Next-OnePlus13R-KRILIKD-AnyKernel3.zip` | Ядро для **OnePlus 13R** (исходники OnePlus) |
| `6.1.157-…-KernelSU-Next-Ace5-KRILIKD-AnyKernel3.zip` | Ядро для **OnePlus Ace 5** (исходники OnePlus) |
| `6.12.69-…-NoRoot-KRILIKD-AnyKernel3.zip` | Ядро OnePlus 15R **без root**, для Magisk (с FAIR) |
| `KernelSU_Next_v3.4.2-…_33778-release.apk` | Менеджер KernelSU-Next, тот же version code, что у ядер (не для ядра без root) |
| `KernelSU_Next_v3.4.2-…-spoofed_33778-release.apk` | Тот же менеджер под другим именем пакета (spoofed). Ставьте **один** из двух |
| `NoMount-Metamodule-v2.4.1-….zip` | Метамодуль NoMount из того же коммита, что и ядра (ставится через менеджер) |
| `VPNHide-Builtin-Module-v1.3.1-….zip` | Компаньон встроенного VPN Hide (`vpnhide-kmod` поверх **не** ставить) |
| `SHA256SUMS.txt` | Контрольные суммы всех файлов |

### 🛠 Установка

1. **Сохраните стоковый `boot` / `init_boot`** и держите способ восстановления (fastboot или ПК).
2. Посмотрите версию ядра: `uname -r` (Настройки → О телефоне → ядро) на стоковом ядре. На телефоне с KRILIKD или другим ядром с SUSFS эта строка может быть подменена; настоящую показывает `cat /proc/version`. Стоит ли уже KRILIKD: `cat /sys/kernel/krilikd/caps` в root-оболочке (файл есть только у KRILIKD). Две сборки 6.12 различаются подверсией, берите совпадающую. На **13R** берите файл с `OnePlus13R`, на **Ace 5** — файл с `Ace5`, и ни то ни другое — для OnePlus 12. **На OnePlus 12** начинайте с AOSP-файла GKI (без `OnePlus12` в имени); файл с `OnePlus12` — сборка из исходников OnePlus, её пробуют взамен, если первая телефону не подошла. Прошейте AnyKernel3 ZIP **для своего** устройства через Kernel Flasher, Horizon или recovery — см. [установку](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/README.ru.md).
3. Перезагрузитесь, поставьте **менеджер KernelSU-Next** из этого релиза, затем модули **NoMount** и **VPN Hide**, если пользуетесь ими.
4. **Ядро без root (OnePlus 15R, Magisk):** прошейте ZIP с `NoRoot` так же и перезагрузитесь, затем установите или пропатчите **Magisk** как обычно. Менеджер KernelSU-Next для него не нужен.
5. Для exec gate установите **[KriZygisk](https://github.com/krilikd-factory/KriZygisk)** — он сам включает шлюз, настраивать ничего не нужно.

> [!WARNING]
> Ядро — самый нижний слой системы. Прошивайте только сборку для своего устройства и ветки прошивки, сохраните стоковый образ и не прошивайте телефон, который не сможете восстановить. Все сборки собраны и проверены в CI; на момент публикации ни одну из них ещё не загружали на телефоне. Сборку для OnePlus 12 из исходников OnePlus на OnePlus 12 не загружал ещё никто — считайте её пробной.

### 🔗 Ссылки

[Exec gate](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/krilikd-exec-gate.md) · [Функции](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/features.md) · [Установка](https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/docs/README.ru.md) · [Telegram](https://t.me/KRILIKD)

---

<sub>Built on the work of Android Common Kernel / GKI, OnePlusOSS kernel sources, Wild Kernels, KernelSU, KernelSU-Next, SUSFS, NoMount, Baseband Guard, DroidSpaces, Re-Kernel, VPN Hide, USB Arsenal, BORE, ADIOS, Sultan's sched/fair, PELT, kernfs and RCU work, and AnyKernel3 — see <a href="https://github.com/krilikd-factory/KRILIKD-kernel/blob/main/THIRD_PARTY_NOTICES.md">THIRD_PARTY_NOTICES.md</a>.</sub>
