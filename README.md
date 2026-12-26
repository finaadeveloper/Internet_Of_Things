<div align="center">

# 🌐 UAS Internet of Things
### Monitoring Suhu, Kelembapan & Cahaya dengan ESP32 + MQTT + Dashboard Flutter

![ESP32](https://img.shields.io/badge/ESP32-E7352C?style=for-the-badge&logo=espressif&logoColor=white)
![Arduino](https://img.shields.io/badge/Arduino_IDE-00979D?style=for-the-badge&logo=arduino&logoColor=white)
![MQTT](https://img.shields.io/badge/MQTT-660066?style=for-the-badge&logo=mqtt&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Broker_di_Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)

</div>

---

## 📑 Daftar Isi
- [Tentang Proyek](#-tentang-proyek)
- [Fitur](#-fitur)
- [Arsitektur](#️-arsitektur-sistem)
- [Komponen & Skema Pin](#-komponen--skema-pin)
- [Topik MQTT](#-topik-mqtt)
- [Panduan Menjalankan](#-panduan-menjalankan)
- [Dokumentasi](#-dokumentasi--bukti)
- [Masalah Umum](#-masalah-umum)
- [Struktur Repo](#-struktur-repo)

## 📖 Tentang Proyek
Proyek UAS mata kuliah **Internet of Things**. ESP32 membaca **suhu dan kelembapan** (DHT22) serta **intensitas cahaya** (LDR), lalu mengirimnya ke **broker MQTT**. Data ditampilkan di **dashboard Flutter**, dan pengiriman bisa **dimulai atau dihentikan dari jarak jauh** lewat pesan `START` dan `STOP`.

Repo ini dibuat agar bisa dipakai ulang: ganti konfigurasi, rangkai komponen, dan sistem langsung berjalan.

## ✨ Fitur
- 🌡️ Suhu dan kelembapan dengan **DHT22**
- 💡 Intensitas cahaya dengan **LDR** (skala 0–1023)
- 📡 Publish ke 3 topik MQTT setiap **2 detik**
- ▶️ Kontrol jarak jauh `START` / `STOP`
- 🔴 **LED indikator** menyala saat data dikirim
- 🔁 **Auto-reconnect** ke Wi-Fi dan MQTT
- 📱 **Dashboard Flutter** untuk memantau dan mengontrol

## 🏗️ Arsitektur Sistem
```mermaid
flowchart LR
  S1[DHT22] --> E[ESP32]
  S2[LDR] --> E
  E -->|Wi-Fi| B[(MQTT Broker)]
  B -->|Subscribe| D[Dashboard Flutter]
  D -->|START / STOP| B
  B -->|UAS25-IOT/Status| E
  E --> L[LED]
```

## 🧰 Komponen & Skema Pin
| Komponen | Jumlah | Keterangan |
|---|---|---|
| ESP32 Dev Module | 1 | Mikrokontroler |
| DHT22 | 1 | Suhu dan kelembapan |
| LDR | 1 | Sensor cahaya |
| Resistor 10 kΩ | 1–2 | LDR (dan pull-up DHT22 4 kaki) |
| Resistor 220 Ω | 1 | LED |
| LED | 1 | Indikator |

| Komponen | Pin ESP32 | Rangkaian |
|---|---|---|
| DHT22 (DATA) | GPIO16 | VCC → 3V3, GND → GND. DHT22 4 kaki: resistor 10 kΩ antara DATA dan VCC |
| LDR | GPIO34 (ADC1) | LDR antara 3V3 dan GPIO34, resistor 10 kΩ antara GPIO34 dan GND |
| LED | GPIO21 | GPIO21 → resistor 220 Ω → LED → GND |

## 📨 Topik MQTT
`<ID>` adalah pengenal unik milikmu (diisi di konfigurasi).

| Topik | Arah | Isi |
|---|---|---|
| `UAS25-IOT/<ID>/SUHU` | ESP32 → broker | Suhu (°C, 1 desimal) |
| `UAS25-IOT/<ID>/KELEMBAPAN` | ESP32 → broker | Kelembapan (%, 1 desimal) |
| `UAS25-IOT/<ID>/LUMEN` | ESP32 → broker | Cahaya 0–1023 |
| `UAS25-IOT/Status` | broker → ESP32 | `START` atau `STOP` |

Nilai ADC ESP32 (0–4095) dibagi 4 agar berskala 0–1023.

---

## 🚀 Panduan Menjalankan

### Langkah 1: Siapkan broker MQTT (contoh: Mosquitto di Ubuntu)
```bash
sudo apt update
sudo apt install mosquitto mosquitto-clients -y

# buat user dan password
sudo mosquitto_passwd -c /etc/mosquitto/passwd NAMA_USER
```
Buat file konfigurasi `/etc/mosquitto/conf.d/uas.conf`:
```
listener 1883
allow_anonymous false
password_file /etc/mosquitto/passwd
```
Mulai ulang dan cek IP server:
```bash
sudo systemctl restart mosquitto
hostname -I
```
> Perangkat harus berada di **jaringan yang sama** dengan broker, dan port **1883** tidak boleh diblokir firewall (`sudo ufw allow 1883`).

Uji broker dari terminal:
```bash
mosquitto_sub -h IP_BROKER -u NAMA_USER -P PASSWORD -t "UAS25-IOT/#" -v
```

### Langkah 2: Program ESP32
1. Pasang **Arduino IDE** dan board **esp32 by Espressif Systems** (Boards Manager).
2. Pasang library lewat Library Manager: `PubSubClient` (Nick O'Leary), `DHT sensor library` (Adafruit), `Adafruit Unified Sensor`.
3. Rangkai komponen sesuai skema pin.
4. Buat file **`secrets.h`** di folder `UAS/` (salin dari `secrets.example.h`) dan isi dengan datamu:
   ```cpp
   const char* WIFI_SSID   = "NAMA_WIFI";
   const char* WIFI_PASS   = "PASSWORD_WIFI";
   const char* MQTT_SERVER = "IP_BROKER";
   const int   MQTT_PORT   = 1883;
   const char* MQTT_USER   = "NAMA_USER";
   const char* MQTT_PASS   = "PASSWORD_MQTT";
   const char* NIM         = "ID_KAMU";
   ```
5. Pilih board **ESP32 Dev Module**, pilih port, lalu **Upload**.
6. Buka **Serial Monitor** dengan baud rate **115200**.

### Langkah 3: Mulai kirim data
Kirim `START` ke topik status:
```bash
mosquitto_pub -h IP_BROKER -u NAMA_USER -P PASSWORD -t "UAS25-IOT/Status" -m "START"
```
LED menyala dan data masuk setiap 2 detik. Kirim `STOP` untuk menghentikan.

### Langkah 4: Dashboard Flutter
Prasyarat: **Flutter SDK** terpasang (`flutter doctor` tanpa masalah) dan HP berada di jaringan yang sama dengan broker.
```bash
cd dashboard
flutter pub get
flutter run
```
Isi alamat broker, username, dan password di pengaturan aplikasi atau pada bagian konfigurasi di `lib/main.dart`, lalu pastikan ID pada topik sama dengan yang dipakai ESP32.

Membuat file APK untuk dipasang di HP:
```bash
flutter build apk --release
```
Hasilnya ada di `build/app/outputs/flutter-apk/app-release.apk`.

---

## 📸 Dokumentasi & Bukti

### Rangkaian
<p align="center">
  <img src="./docs/rangkaian-1.jpg" width="45%" />
  <img src="./docs/rangkaian-2.jpg" width="45%" />
</p>

### Serial Monitor dan Data MQTT
<p align="center">
  <img src="./docs/serial-monitor.png" width="45%" />
  <img src="./docs/mqtt-data.png" width="45%" />
</p>

### Dashboard Android
<p align="center">
  <img src="./docs/dashboard-1.png" width="30%" />
  <img src="./docs/dashboard-2.png" width="30%" />
</p>

### Contoh keluaran Serial Monitor
```
Menghubungkan ke MQTT broker...terhubung
Subscribe: UAS25-IOT/Status
Pesan masuk [UAS25-IOT/Status] : START
>> START: pengiriman data DIMULAI
Suhu: 28.5 C  -> UAS25-IOT/<ID>/SUHU
Kelembapan: 65.0 %  -> UAS25-IOT/<ID>/KELEMBAPAN
Lumen (LDR raw 2048 -> 512) -> UAS25-IOT/<ID>/LUMEN
```
*(angka hanya contoh)*

## 🛠️ Masalah Umum
| Gejala | Kemungkinan penyebab dan solusi |
|---|---|
| Serial Monitor hanya menampilkan titik-titik | Wi-Fi gagal. Periksa SSID dan password, dan pastikan hotspot memakai pita **2,4 GHz** (ESP32 tidak mendukung 5 GHz) |
| `gagal, rc=-2` | Broker tidak terjangkau. Periksa IP, port 1883, firewall, dan satu jaringan |
| `gagal, rc=4` atau `rc=5` | Username atau password MQTT salah, atau user tidak punya izin |
| `Gagal membaca DHT22` | Periksa kabel DATA di GPIO16 dan resistor pull-up 10 kΩ |
| Nilai LDR tidak berubah | Pastikan LDR di pin ADC1 (GPIO34), bukan pin tanpa ADC |
| Data tidak muncul walau terhubung | Kirim `START` ke `UAS25-IOT/Status` dulu |
| Dashboard tidak menerima data | Periksa alamat broker dan ID pada topik, lalu pastikan HP satu jaringan dengan broker |

## 📂 Struktur Repo
```
Internet_Of_Things/
├── UAS/
│   ├── UAS.ino
│   └── secrets.example.h   # contoh konfigurasi (salin jadi secrets.h)
├── dashboard/              # aplikasi Flutter
├── docs/                   # foto dan tangkapan layar
├── .gitignore              # mengabaikan secrets.h
├── LICENSE
└── README.md
```

## 🔒 Keamanan
`secrets.h` berisi kredensial dan **tidak boleh diunggah**. File itu sudah diabaikan lewat `.gitignore`. Jangan menaruh password asli di kode, README, atau screenshot.

## 📄 Lisensi
Dirilis di bawah lisensi [MIT](./LICENSE). Silakan dipakai dan dimodifikasi.

## 👩‍💻 Pembuat
**Ikfina Arzaqi**

[![LinkedIn](https://img.shields.io/badge/LinkedIn-7C3AED?style=flat-square&logo=linkedin&logoColor=white)](https://id.linkedin.com/in/ikfina-arzaqi)
[![Portfolio](https://img.shields.io/badge/Portfolio-6D28D9?style=flat-square&logo=vercel&logoColor=white)](https://portofolioikfinaarzaqi.vercel.app/)

<img src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,14,6&height=100&section=footer"/>
