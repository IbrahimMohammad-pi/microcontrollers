#include <SoftwareSerial.h>

// FPGA TX -> Arduino D10.
// Arduino D11 -> 1k -> FPGA RX.
// FPGA RX -> 2k -> GND.
// FPGA GND -> Arduino GND.
const int FPGA_RX_PIN = 10;
const int FPGA_TX_PIN = 11;

SoftwareSerial fpga(FPGA_RX_PIN, FPGA_TX_PIN);

void printByte(const char label[], byte value) {
  Serial.print(label);
  Serial.print(" '");
  if (value >= 32 && value <= 126) {
    Serial.write(value);
  } else {
    Serial.print(".");
  }
  Serial.print("' 0x");
  if (value < 16) {
    Serial.print("0");
  }
  Serial.println(value, HEX);
}

void setup() {
  pinMode(LED_BUILTIN, OUTPUT);

  Serial.begin(115200);
  fpga.begin(9600);

  Serial.println("FPGA UART basic test");
  Serial.println("Press * on the FPGA keypad: Arduino should receive '?' and reply 'R'.");
  Serial.println("Type one character here and press Send to transmit it to the FPGA.");
}

void loop() {
  while (fpga.available()) {
    byte value = (byte)fpga.read();
    printByte("FPGA -> Arduino", value);

    if (value == '?') {
      delay(100);
      for (byte i = 0; i < 3; i++) {
        fpga.write('R');
        printByte("Arduino -> FPGA", 'R');
        delay(60);
      }
    }

    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
  }

  while (Serial.available()) {
    byte value = (byte)Serial.read();

    if (value == '\r' || value == '\n') {
      continue;
    }

    fpga.write(value);
    printByte("USB -> FPGA", value);
  }
}
