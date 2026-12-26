// FirebaseESP32.h must be included before WiFi.h
#include "FirebaseESP32.h"
#include <WiFi.h>
#include <DHT.h>

// ===============================
// FIREBASE
// ===============================

#define FIREBASE_HOST ""

// Database Secret kamu
#define FIREBASE_AUTH ""

// ===============================
// WIFI
// ===============================

#define WIFI_SSID ""
#define WIFI_PASSWORD "  "

// ===============================
// PATH DATABASE (harus sama dengan aplikasi Flutter)
// ===============================

#define PATH_SUHU       "/esiot-db/sensor/suhu"
#define PATH_KELEMBAPAN "/esiot-db/sensor/kelembapan"
#define PATH_LED        "/esiot-db/kontrol/led"

// ===============================
// DHT SENSOR
// ===============================

#define DHTPIN 4
#define DHTTYPE DHT22

DHT dht(DHTPIN, DHTTYPE);

// ===============================
// LED
// ===============================

int led = 12;

// ===============================
// FIREBASE DATA
// ===============================

FirebaseData firebaseData;
FirebaseData ledData;

FirebaseConfig config;
FirebaseAuth auth;

// Kirim sensor tiap 2 detik (DHT22 butuh jeda minimal 2 detik)
unsigned long lastSensorMillis = 0;
const unsigned long SENSOR_INTERVAL = 2000;

// ===============================
// SETUP
// ===============================

void setup()
{
  Serial.begin(9600);

  dht.begin();

  pinMode(led, OUTPUT);
  digitalWrite(led, LOW);

  // ===============================
  // CONNECT TO WIFI
  // ===============================

  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  Serial.print("Connecting to Wi-Fi");

  while (WiFi.status() != WL_CONNECTED)
  {
    Serial.print(".");
    delay(300);
  }

  Serial.println();
  Serial.print("Connected with IP: ");
  Serial.println(WiFi.localIP());
  Serial.println();

  // ===============================
  // FIREBASE CONFIGURATION
  // ===============================

  config.database_url = "https://" FIREBASE_HOST;
  config.signer.tokens.legacy_token = FIREBASE_AUTH;

  Firebase.begin(&config, &auth);
  Firebase.reconnectWiFi(true);
}

// ===============================
// SENSOR UPDATE
// ===============================

void sensorUpdate()
{
  float h = dht.readHumidity();
  float t = dht.readTemperature();

  // Check DHT sensor
  if (isnan(h) || isnan(t))
  {
    Serial.println(F("Failed to read from DHT sensor!"));
    return;
  }

  Serial.print(F("Humidity: "));
  Serial.print(h);
  Serial.print(F("% Temperature: "));
  Serial.print(t);
  Serial.println(F(" C"));

  // ===============================
  // SEND SUHU TO FIREBASE
  // ===============================

  if (Firebase.setFloat(firebaseData, PATH_SUHU, t))
  {
    Serial.println("Suhu terkirim -> " + firebaseData.dataPath());
  }
  else
  {
    Serial.println("Suhu GAGAL: " + firebaseData.errorReason());
  }

  // ===============================
  // SEND KELEMBAPAN TO FIREBASE
  // ===============================

  if (Firebase.setFloat(firebaseData, PATH_KELEMBAPAN, h))
  {
    Serial.println("Kelembapan terkirim -> " + firebaseData.dataPath());
  }
  else
  {
    Serial.println("Kelembapan GAGAL: " + firebaseData.errorReason());
  }

  Serial.println("------------------------------------");
}

// ===============================
// LED UPDATE
// ===============================

void ledUpdate()
{
  if (Firebase.getInt(ledData, PATH_LED))
  {
    int ledValue = ledData.intData();

    Serial.print("LED dari Firebase: ");
    Serial.println(ledValue);

    digitalWrite(led, ledValue == 1 ? HIGH : LOW);
  }
  else
  {
    Serial.println("Gagal baca LED: " + ledData.errorReason());
  }
}

// ===============================
// LOOP
// ===============================

void loop()
{
  // Update sensor tiap 2 detik
  if (millis() - lastSensorMillis >= SENSOR_INTERVAL)
  {
    lastSensorMillis = millis();
    sensorUpdate();
  }

  // Baca status LED dari Firebase
  ledUpdate();

  delay(100);
}