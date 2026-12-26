<div align="center">

# 🌐 UAS Internet of Things
### Monitoring Suhu, Kelembapan & Cahaya dengan ESP32 + MQTT + Dashboard Flutter

![ESP32](https://img.shields.io/badge/ESP32-E7352C?style=for-the-badge&logo=espressif&logoColor=white)
![MQTT](https://img.shields.io/badge/MQTT-660066?style=for-the-badge&logo=mqtt&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Arduino](https://img.shields.io/badge/Arduino_IDE-00979D?style=for-the-badge&logo=arduino&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Mosquitto_di_Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)

</div>

---

## 📖 Tentang Proyek
ESP32 membaca **suhu dan kelembapan** (DHT22) serta **intensitas cahaya** (LDR), lalu mengirimnya ke **broker MQTT**. Data ditampilkan di **dashboard Android (Flutter)**, dan pengiriman bisa dimulai atau dihentikan dari jarak jauh dengan pesan `START` dan `STOP`.

## ✨ Fitur
- 🌡️💧💡 Sensor DHT22 dan LDR, data dikirim setiap 2 detik
- ▶️ Kontrol jarak jauh `START` / `STOP`, LED menyala saat data dikirim
- 🔁 Auto-reconnect ke Wi-Fi dan MQTT
- 🔐 Hak akses per pengguna dengan ACL Mosquitto
- 📱 Dashboard Flutter: Monitor, Grafik, Log, dan Setelan

## 🏗️ Arsitektur
```mermaid
flowchart LR
  S[DHT22 + LDR] --> E[ESP32]
  E -->|Wi-Fi| B[(MQTT Broker)]
  B --> D[Dashboard Flutter]
  D -->|START / STOP| B
  B -->|Status| E
```

## 🔌 Rangkaian
| Komponen | Pin ESP32 | Keterangan |
|---|---|---|
| DHT22 (DATA) | GPIO16 | VCC → 3V3. DHT22 4 kaki: resistor 10 kΩ antara DATA dan VCC |
| LDR | GPIO34 | LDR ke 3V3, resistor 10 kΩ ke GND |
| LED | GPIO21 | Lewat resistor 220 Ω ke GND |

## 📨 Topik MQTT
| Topik | Arah | Isi |
|---|---|---|
| `UAS25-IOT/<NIM>/SUHU` | ESP32 → broker | Suhu (°C) |
| `UAS25-IOT/<NIM>/KELEMBAPAN` | ESP32 → broker | Kelembapan (%) |
| `UAS25-IOT/<NIM>/LUMEN` | ESP32 → broker | Cahaya (0–1023) |
| `UAS25-IOT/Status` | broker → ESP32 | `START` / `STOP` |

## 🔐 Hak Akses (ACL)
| Pengguna | Akses |
|---|---|
| User 1 (perangkat) | Baca dan tulis |
| Admin | Hanya baca |

## 🚀 Cara Menjalankan
**1. Broker** (contoh Mosquitto di Ubuntu)
```bash
sudo apt install mosquitto mosquitto-clients -y
sudo mosquitto_passwd -c /etc/mosquitto/passwd NAMA_USER
```
Isi `/etc/mosquitto/conf.d/uas.conf`:
```
listener 1883 0.0.0.0
allow_anonymous false
password_file /etc/mosquitto/passwd
acl_file /etc/mosquitto/acl
```
Isi `/etc/mosquitto/acl`:
```
user USER_1
topic readwrite UAS25-IOT/<NIM>/#
topic readwrite UAS25-IOT/Status

user USER_ADMIN
topic read UAS25-IOT/<NIM>/#
topic read UAS25-IOT/Status
```
Lalu `sudo systemctl restart mosquitto`.

**2. ESP32**
1. Arduino IDE → pasang board *esp32 by Espressif Systems*
2. Library: `PubSubClient`, `DHT sensor library`, `Adafruit Unified Sensor`
3. Buka `UAS/UAS.ino`, isi bagian **KONFIGURASI** (Wi-Fi, IP broker, user, password, NIM)
4. Pilih **ESP32 Dev Module** → Upload → Serial Monitor **115200**

**3. Mulai kirim data**
```bash
mosquitto_pub -h IP_BROKER -u USER -P PASSWORD -t "UAS25-IOT/Status" -m "START"
```

**4. Dashboard**
```bash
cd dashboard
flutter pub get
flutter run
```
Isi alamat broker, user, dan password di tab **Setelan**.

> ⚠️ Jangan mengunggah password Wi-Fi atau MQTT yang asli ke repo publik.

## 📱 Dashboard Android
| Tab | Fungsi |
|---|---|
| Monitor | Kartu suhu, kelembapan, cahaya, serta tombol START dan STOP |
| Grafik | Grafik garis tiap sensor |
| Log | Catatan pesan publish dan subscribe |
| Setelan | Ubah broker, user, password, dan topik |

## 📸 Dokumentasi

**Konfigurasi broker**
<p align="center">
  <img src="./docs/01-buat-user-mqtt.png" width="48%" />
  <img src="./docs/03-konfigurasi-conf.png" width="48%" />
</p>
<p align="center">
  <img src="./docs/04-konfigurasi-acl.png" width="48%" />
  <img src="./docs/05-login-mqtt-explorer.png" width="48%" />
</p>

**Pengujian hak akses**
<p align="center">
  <img src="./docs/06-publish-berhasil.png" width="48%" />
  <img src="./docs/07-publish-ditolak-admin.png" width="48%" />
</p>
<p align="center"><i>Kiri: publish berhasil oleh User 1. Kanan: admin ditolak (Not authorized) karena hanya boleh membaca.</i></p>

**ESP32 dan kontrol**
<p align="center">
  <img src="./docs/08-serial-monitor.png" width="48%" />
  <img src="./docs/09-mqtt-explorer-start-stop.png" width="48%" />
</p>

**Dashboard**
<p align="center">
  <img src="./docs/10-dashboard-monitor.png" width="23%" />
  <img src="./docs/11-dashboard-grafik.png" width="23%" />
  <img src="./docs/12-dashboard-log.png" width="23%" />
  <img src="./docs/13-dashboard-setelan.png" width="23%" />
</p>

## 🛠️ Masalah Umum
| Gejala | Solusi |
|---|---|
| Hanya titik-titik di Serial Monitor | Wi-Fi gagal. Cek SSID/password dan pakai hotspot **2,4 GHz** |
| `gagal, rc=-2` | Broker tidak terjangkau. Cek IP, port 1883, dan satu jaringan |
| `gagal, rc=5` | Username atau password MQTT salah |
| Data tidak masuk | Kirim `START` ke `UAS25-IOT/Status` |
| `Not authorized` saat publish | User tidak punya hak tulis di ACL |

## 📂 Struktur Repo
```
Internet_Of_Things/
├── UAS/UAS.ino
├── dashboard/     # aplikasi Flutter
├── docs/          # bukti dan tangkapan layar
└── README.md
```

## 👩‍💻 Pembuat
**Ikfina Arzaqi**

[![LinkedIn](https://img.shields.io/badge/LinkedIn-7C3AED?style=flat-square&logo=linkedin&logoColor=white)](https://id.linkedin.com/in/ikfina-arzaqi)
[![Portfolio](https://img.shields.io/badge/Portfolio-6D28D9?style=flat-square&logo=vercel&logoColor=white)](https://portofolioikfinaarzaqi.vercel.app/)

<img src="https://capsule-render.vercel.app/api?type=waving&color=gradient&customColorList=12,14,6&height=100&section=footer"/>
