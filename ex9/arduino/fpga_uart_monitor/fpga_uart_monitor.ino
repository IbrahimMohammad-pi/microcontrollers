#include <SoftwareSerial.h>

// FPGA TX -> Arduino D10.
// Arduino D11 -> 1k -> FPGA RX.
// FPGA RX -> 2k -> GND.
// FPGA GND -> Arduino GND.
const int FPGA_RX_PIN = 10;
const int FPGA_TX_PIN = 11;

const byte SOF = 0xA5;
const byte XOR_KEY = 0x5A;

const byte PKT_START = 0x10;
const byte PKT_RAND_REQ = 0x11;
const byte PKT_KEY_PRESS = 0x12;
const byte PKT_WIN = 0x13;
const byte PKT_FAIL = 0x14;

const byte PKT_STEP = 0x20;
const byte PKT_ACK = 0x21;
const byte PKT_ERROR = 0x22;

const char SIMON_KEYS[] = {'1', '2', '3', '4'};

SoftwareSerial fpga(FPGA_RX_PIN, FPGA_TX_PIN);

byte rxState = 0;
byte rxType = 0;
byte rxPayload = 0;
uint32_t rng = 0x12345678;

byte checksum(byte type, byte payload) {
  return type ^ payload ^ XOR_KEY;
}

void sendPacket(byte type, byte payload) {
  fpga.write(SOF);
  fpga.write(type);
  fpga.write(payload);
  fpga.write(checksum(type, payload));
}

byte randomSimonKey() {
  rng ^= rng << 13;
  rng ^= rng >> 17;
  rng ^= rng << 5;
  return SIMON_KEYS[rng & 0x03];
}

void handlePacket(byte type, byte payload) {
  if (type == PKT_START) {
    rng ^= micros();
    Serial.println("START");
    sendPacket(PKT_ACK, PKT_START);
  } else if (type == PKT_RAND_REQ) {
    byte key = randomSimonKey();
    Serial.print("LEVEL ");
    Serial.print(payload);
    Serial.print(" STEP ");
    Serial.println((char)key);
    sendPacket(PKT_STEP, key);
  } else if (type == PKT_KEY_PRESS) {
    Serial.print("KEY ");
    Serial.println((char)payload);
  } else if (type == PKT_WIN) {
    Serial.print("WIN SCORE ");
    Serial.println(payload);
    sendPacket(PKT_ACK, PKT_WIN);
  } else if (type == PKT_FAIL) {
    Serial.print("FAIL SCORE ");
    Serial.println(payload);
    sendPacket(PKT_ACK, PKT_FAIL);
  } else {
    Serial.print("UNKNOWN 0x");
    Serial.println(type, HEX);
    sendPacket(PKT_ERROR, type);
  }
}

void consumeByte(byte value) {
  if (rxState == 0) {
    if (value == SOF) {
      rxState = 1;
    }
  } else if (rxState == 1) {
    rxType = value;
    rxState = 2;
  } else if (rxState == 2) {
    rxPayload = value;
    rxState = 3;
  } else {
    if (value == checksum(rxType, rxPayload)) {
      handlePacket(rxType, rxPayload);
    } else {
      Serial.println("BAD CHECKSUM");
      sendPacket(PKT_ERROR, rxType);
    }
    rxState = 0;
  }
}

void setup() {
  pinMode(LED_BUILTIN, OUTPUT);

  Serial.begin(115200);
  fpga.begin(9600);

  rng ^= micros();
  Serial.println("Simon UART server ready");
}

void loop() {
  while (fpga.available()) {
    consumeByte((byte)fpga.read());
    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
  }
}
