<div align="center">

# 🌐 UAS Internet of Things
### Monitoring Suhu, Kelembapan & Cahaya dengan ESP32 + MQTT

![ESP32](https://img.shields.io/badge/ESP32-E7352C?style=for-the-badge&logo=espressif&logoColor=white)
![Arduino](https://img.shields.io/badge/Arduino_IDE-00979D?style=for-the-badge&logo=arduino&logoColor=white)
![MQTT](https://img.shields.io/badge/MQTT-660066?style=for-the-badge&logo=mqtt&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Broker_di_Ubuntu_VM-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)
![C++](https://img.shields.io/badge/C++-00599C?style=for-the-badge&logo=cplusplus&logoColor=white)

</div>

---

## 📖 Tentang Proyek
Proyek UAS mata kuliah **Internet of Things** (Politeknik Negeri Semarang). ESP32 membaca **suhu dan kelembapan** dari sensor DHT22 serta **intensitas cahaya** dari LDR, lalu mengirimkannya ke **broker MQTT** yang berjalan di VM Ubuntu. Pengiriman data bisa **dimulai dan dihentikan dari jarak jauh** lewat pesan `START` dan `STOP`.

## ✨ Fitur
- 🌡️ Membaca suhu dan kelembapan dengan **DHT22**
- 💡 Membaca intensitas cahaya dengan **LDR** (nilai 0–1023)
- 📡 Publish ke 3 topik MQTT setiap **2 detik**
- ▶️ Kontrol jarak jauh: `START` memulai, `STOP` menghentikan pengiriman data
- 🔴 **LED indikator**: menyala saat data sedang dikirim
- 🔁 **Auto-reconnect** otomatis ke Wi-Fi dan MQTT bila terputus
- 🛡️ Penanganan galat: data DHT22 tidak dikirim bila sensor gagal membaca

## 🧰 Komponen
| Komponen | Keterangan |
|---|---|
| Mikrokontroler | ESP32 Dev Module |
| Sensor suhu & kelembapan | DHT22 |
| Sensor cahaya | LDR + resistor 10 kΩ |
| Indikator | LED + resistor 220 Ω |
| Koneksi | Wi-Fi (hotspot HP) |
| Protokol | MQTT (PubSubClient) |
| Broker | MQTT broker pada VM Ubuntu |

## 🏗️ Arsitektur Sistem
```mermaid
flowchart LR
  S1[DHT22<br/>Suhu & Kelembapan] --> E[ESP32]
  S2[LDR<br/>Cahaya] --> E
  E -->|Wi-Fi| B[(MQTT Broker<br/>VM Ubuntu)]
  B -->|Subscribe| D[Dashboard / MQTT Client]
  D -->|START / STOP| B
  B -->|UAS25-IOT/Status| E
  E --> L[LED indikator]
```

## 🔌 Skema Pin
| Komponen | Pin ESP32 | Catatan |
|---|---|---|
| DHT22 (DATA) | GPIO16 | VCC → 3V3, GND → GND. Pada DHT22 4 kaki, pasang resistor 10 kΩ antara DATA dan VCC |
| LDR | GPIO34 (ADC1) | LDR antara 3V3 dan GPIO34, resistor 10 kΩ antara GPIO34 dan GND |
| LED | GPIO21 | GPIO21 → resistor 220 Ω → LED → GND |

> GPIO23 tidak memiliki ADC, jadi LDR memakai GPIO34 (ADC1).

## 📨 Topik MQTT
| Topik | Arah | Isi |
|---|---|---|
| `UAS25-IOT/<NIM>/SUHU` | Publish | Suhu dalam °C (1 desimal) |
| `UAS25-IOT/<NIM>/KELEMBAPAN` | Publish | Kelembapan dalam % (1 desimal) |
| `UAS25-IOT/<NIM>/LUMEN` | Publish | Nilai cahaya 0–1023 |
| `UAS25-IOT/Status` | Subscribe | `START` atau `STOP` |

Nilai LDR dari ADC ESP32 (0–4095) dibagi 4 agar berskala 0–1023, sesuai skala dashboard.

## 📸 Dokumentasi & Bukti

### Rangkaian Perangkat Keras
<p align="center">
  <img src="./docs/rangkaian-1.jpg" width="45%" />
  <img src="./docs/rangkaian-2.jpg" width="45%" />
</p>
<p align="center"><i>Rangkaian ESP32, DHT22, LDR, dan LED</i></p>

### Serial Monitor
<p align="center">
  <img src="./docs/serial-monitor.png" width="70%" />
</p>

### Data di Broker / Dashboard
<p align="center">
  <img src="./docs/dashboard.png" width="70%" />
</p>
<p align="center"><i>Data suhu, kelembapan, dan lumen yang diterima lewat MQTT</i></p>

### Kontrol START / STOP
<p align="center">
  <img src="./docs/start-stop.png" width="70%" />
</p>

## 🧪 Contoh Keluaran Serial Monitor
Format keluaran dari program (angka hanya contoh):
```
Menghubungkan ke MQTT broker...terhubung
Subscribe: UAS25-IOT/Status
Pesan masuk [UAS25-IOT/Status] : START
>> START: pengiriman data DIMULAI
Suhu: 28.5 C  ->
