/*
  UAS Internet of Things - ESP32
  Nama : Ikfina Arzaqi
  NIM  : 3.34.25.3.10

  Fungsi:
  1. Konek WiFi (hotspot HP) dan broker MQTT dengan User 1 (uas25_ikfina)
  2. Baca DHT22 (suhu + kelembapan) dan LDR (analog)
  3. Publish ke:
       UAS25-IOT/<NIM>/SUHU
       UAS25-IOT/<NIM>/KELEMBAPAN
       UAS25-IOT/<NIM>/LUMEN
  4. Subscribe UAS25-IOT/Status :
       "START" -> mulai publish data
       "STOP"  -> berhenti publish data

  Board   : ESP32 Dev Module (install "esp32 by Espressif Systems" di Boards Manager)
  Library : PubSubClient (Nick O'Leary), DHT sensor library (Adafruit),
            Adafruit Unified Sensor

  Wiring:
    DHT22 : VCC -> 3V3, GND -> GND, DATA -> GPIO16 (D16)
            (kalau DHT22 polos 4 kaki, pasang resistor 10k antara DATA dan VCC)
    LDR   : LDR antara 3V3 dan GPIO34, resistor 10k antara GPIO34 dan GND
    LED   : GPIO21 -> resistor 220 ohm -> LED -> GND
*/

#include <WiFi.h>
#include <PubSubClient.h>
#include <DHT.h>

// ===================== KONFIGURASI =====================
const char* WIFI_SSID = "....";      // <-- ganti
const char* WIFI_PASS = "..";  // <-- ganti

const char* MQTT_SERVER = "10.232.152.25";      // IP VM Ubuntu (broker)
const int   MQTT_PORT   = 1883;
const char* MQTT_USER   = "uas25_ikfina";       // User 1 (Mahasiswa)
const char* MQTT_PASS   = "uas25_ikfina";

const char* NIM = "...";

// Pin (nomor GPIO)
#define DHTPIN   16      // D16
#define DHTTYPE  DHT22   // sensor yang dipakai: DHT22
#define LDR_PIN  34      // ADC1 (boleh ganti 32/33/35/36/39). GPIO23 TIDAK punya ADC
#define LED_PIN  21      // D21

const unsigned long INTERVAL_KIRIM = 2000;  // ms

// ===================== VARIABEL =====================
char TOPIC_SUHU[64];
char TOPIC_HUMI[64];
char TOPIC_LUMEN[64];
const char* TOPIC_STATUS = "UAS25-IOT/Status";

WiFiClient espClient;
PubSubClient client(espClient);
DHT dht(DHTPIN, DHTTYPE);

bool sending = false;            // true setelah menerima START
unsigned long lastSend = 0;

// ===================== WIFI =====================
void setupWifi() {
  Serial.println();
  Serial.print("Menghubungkan ke WiFi: ");
  Serial.println(WIFI_SSID);
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println();
  Serial.print("WiFi terhubung, IP ESP32: ");
  Serial.println(WiFi.localIP());
}

// ===================== CALLBACK (pesan masuk) =====================
void callback(char* topic, byte* payload, unsigned int length) {
  String msg = "";
  for (unsigned int i = 0; i < length; i++) msg += (char)payload[i];
  msg.trim();
  msg.toUpperCase();

  Serial.print("Pesan masuk [");
  Serial.print(topic);
  Serial.print("] : ");
  Serial.println(msg);

  if (String(topic) == TOPIC_STATUS) {
    if (msg == "START") {
      sending = true;
      digitalWrite(LED_PIN, HIGH);
      Serial.println(">> START: pengiriman data DIMULAI");
    } else if (msg == "STOP") {
      sending = false;
      digitalWrite(LED_PIN, LOW);
      Serial.println(">> STOP: pengiriman data DIHENTIKAN");
    }
  }
}

// ===================== RECONNECT MQTT =====================
void reconnect() {
  while (!client.connected()) {
    Serial.print("Menghubungkan ke MQTT broker...");
    String clientId = "uas25_ikfina_esp32_" + String((uint32_t)ESP.getEfuseMac(), HEX);
    if (client.connect(clientId.c_str(), MQTT_USER, MQTT_PASS)) {
      Serial.println("terhubung");
      client.subscribe(TOPIC_STATUS);
      Serial.print("Subscribe: ");
      Serial.println(TOPIC_STATUS);
    } else {
      Serial.print("gagal, rc=");
      Serial.print(client.state());
      Serial.println(" (coba lagi 5 detik)");
      delay(5000);
    }
  }
}

// ===================== BACA + KIRIM SENSOR =====================
void publishSensors() {
  float h = dht.readHumidity();
  float t = dht.readTemperature();

  // ADC ESP32 = 0..4095, dibagi 4 jadi 0..1023 supaya sama dengan skala dashboard
  int ldrRaw = analogRead(LDR_PIN);
  int ldr = ldrRaw / 4;
  char buf[16];

  if (isnan(h) || isnan(t)) {
    Serial.println("Gagal membaca DHT22 (suhu/kelembapan tidak dikirim)");
  } else {
    snprintf(buf, sizeof(buf), "%.1f", t);
    client.publish(TOPIC_SUHU, buf);
    Serial.print("Suhu: ");
    Serial.print(buf);
    Serial.print(" C  -> ");
    Serial.println(TOPIC_SUHU);

    snprintf(buf, sizeof(buf), "%.1f", h);
    client.publish(TOPIC_HUMI, buf);
    Serial.print("Kelembapan: ");
    Serial.print(buf);
    Serial.print(" %  -> ");
    Serial.println(TOPIC_HUMI);
  }

  snprintf(buf, sizeof(buf), "%d", ldr);
  client.publish(TOPIC_LUMEN, buf);
  Serial.print("Lumen (LDR raw ");
  Serial.print(ldrRaw);
  Serial.print(" -> ");
  Serial.print(buf);
  Serial.print(") -> ");
  Serial.println(TOPIC_LUMEN);
  Serial.println("------------------------------");
}

// ===================== SETUP & LOOP =====================
void setup() {
  Serial.begin(115200);
  delay(10);

  pinMode(LED_PIN, OUTPUT);
  digitalWrite(LED_PIN, LOW);
  dht.begin();

  snprintf(TOPIC_SUHU,  sizeof(TOPIC_SUHU),  "UAS25-IOT/%s/SUHU", NIM);
  snprintf(TOPIC_HUMI,  sizeof(TOPIC_HUMI),  "UAS25-IOT/%s/KELEMBAPAN", NIM);
  snprintf(TOPIC_LUMEN, sizeof(TOPIC_LUMEN), "UAS25-IOT/%s/LUMEN", NIM);

  setupWifi();
  client.setServer(MQTT_SERVER, MQTT_PORT);
  client.setCallback(callback);

  Serial.println("ESP32 siap. Kirim START ke UAS25-IOT/Status untuk memulai.");
}

void loop() {
  if (WiFi.status() != WL_CONNECTED) setupWifi();
  if (!client.connected()) reconnect();
  client.loop();

  unsigned long now = millis();
  if (sending && (now - lastSend >= INTERVAL_KIRIM)) {
    lastSend = now;
    publishSensors();
  }
}