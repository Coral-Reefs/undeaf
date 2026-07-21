#include <WiFi.h>
#include <Wire.h>
#include <Adafruit_Sensor.h>
#include <Adafruit_BME680.h>

#include <Firebase_ESP_Client.h>
#include "addons/TokenHelper.h"

// network credentials
#define WIFI_SSID ""
#define WIFI_PASSWORD ""

// Firebase project credentials
#define FIREBASE_PROJECT_ID "safetysphere-db"
#define FIREBASE_API_KEY ""
#define FIREBASE_DATABASE_URL "https://safetysphere-db-default-rtdb.firebaseio.com"

#define UID "S0001"

// Define Firebase Data object
FirebaseData fbdo;
FirebaseAuth auth;
FirebaseConfig config;

// BME680 and LED setup
#define LED_PIN 4      // Fire LED 1
#define LED_PIN2 17    // Fire LED 2
#define MASTER_LED 16  // Master LED (normally ON, turns OFF on alarm)

Adafruit_BME680 bme;
bool signupOK = false;


// Variables for non-blocking LED blinking
unsigned long previousMillis = 0;
const long blinkInterval = 500; // milliseconds to toggle LED state (0.5 seconds)
bool ledState = LOW; // Current state of the blinking LEDs

void setup() {
  Serial.begin(115200);
  pinMode(LED_PIN, OUTPUT);
  pinMode(LED_PIN2, OUTPUT);
  pinMode(MASTER_LED, OUTPUT);
  digitalWrite(LED_PIN, LOW);
  digitalWrite(LED_PIN2, LOW);
  digitalWrite(MASTER_LED, HIGH); // Master LED starts ON

  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Connecting to Wi-Fi");
  while (WiFi.status() != WL_CONNECTED) {
    Serial.print(".");
    delay(300);
  }
  Serial.println("\nConnected to Wi-Fi");

  // Set Firebase project details
  config.api_key = FIREBASE_API_KEY;
  config.database_url = FIREBASE_DATABASE_URL;

  // Sign up anonymously
  if (Firebase.signUp(&config, &auth, "", "")) {
    Serial.println("Firebase anonymous sign-up OK");
    signupOK = true;
  } else {
    Serial.printf("Firebase anonymous sign-up failed: %s\n", config.signer.signupError.message.c_str());
  }

  // Assign the callback function for the long running token generation task
  config.token_status_callback = tokenStatusCallback; 

  Firebase.begin(&config, &auth);
  Firebase.reconnectWiFi(true);

  Wire.begin(21, 22); // Assuming SDA on 21, SCL on 22 for ESP32
  if (!bme.begin(0x76)) {
    Serial.println("Could not find BME680 sensor! Please check wiring.");
    while (1);
  }

  // Set BME680 sensor parameters
  bme.setTemperatureOversampling(BME680_OS_8X);
  bme.setHumidityOversampling(BME680_OS_2X);
  bme.setPressureOversampling(BME680_OS_4X);
  bme.setGasHeater(320, 150);
}

void loop() {
  // Sensor reading
  if (!bme.performReading()) {
    Serial.println("Sensor read failed");
  }

  double temp = bme.temperature;
  float gas = bme.gas_resistance;
  double humid = bme.humidity;

  // Determine actual fire detection based on sensor readings
  bool fire_detected_by_sensor = (temp > 50 && gas < 10000);

  unsigned long currentMillis = millis();
  if (final_fire_status) {
    if (currentMillis - previousMillis >= blinkInterval) {
      previousMillis = currentMillis;
      ledState = !ledState; // Toggle LED state
      digitalWrite(LED_PIN, ledState);
      digitalWrite(LED_PIN2, ledState);
      digitalWrite(MASTER_LED, LOW); // Master LED is opposite
    }
  } else {
    // If no fire, ensure all alarm LEDs are OFF and Master LED is ON
    digitalWrite(LED_PIN, LOW);
    digitalWrite(LED_PIN2, LOW);
    digitalWrite(MASTER_LED, HIGH);
    ledState = LOW; // Reset blink state for next alarm
  }

  // Print sensor readings (actual)
  Serial.print("Temp: ");
  Serial.print(temp);
  Serial.println(" °C");

  Serial.print("Humidity: ");
  Serial.print(humid);
  Serial.println(" %");

  Serial.print("Gas: ");
  Serial.println(gas);

  // Print both sensor-based and final fire status
  Serial.print("Sensor Fire Detected: ");
  Serial.println(fire_detected_by_sensor ? "YES" : "NO");
  Serial.print("Final Fire Status (Manual): ");
  Serial.println(final_fire_status ? "YES" : "NO");


  // Send data to Firebase
  String path = "sensor_data/" + String(UID);
  if (Firebase.ready()) { // Check if Firebase is ready before sending
    Firebase.RTDB.setFloat(&fbdo, path + "/temperature", temp);
    Firebase.RTDB.setFloat(&fbdo, path + "/humidity", humid);
    Firebase.RTDB.setFloat(&fbdo, path + "/gas_resistance", gas);
    Firebase.RTDB.setBool(&fbdo, path + "/fire_detected", final_fire_status); // Send the final status
    Serial.println("Data sent to Firebase");
  } else {
    Serial.println("Firebase not ready to send data.");
  }

  // Short delay for stability, not for blinking
  delay(100);
}