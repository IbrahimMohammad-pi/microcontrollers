#include <SoftwareSerial.h>

// FPGA TX -> Arduino D10.
// Arduino D11 -> 1k -> FPGA RX.
// FPGA RX -> 2k -> GND.
// FPGA GND -> Arduino GND.
const int FPGA_RX_PIN = 10;
const int FPGA_TX_PIN = 11;

SoftwareSerial fpga(FPGA_RX_PIN, FPGA_TX_PIN);

void setup() {
  pinMode(LED_BUILTIN, OUTPUT);

  Serial.begin(115200);  // Arduino USB Serial Monitor.
  fpga.begin(9600);      // FPGA UART.

  Serial.println("Waiting for FPGA bytes...");
}

void loop() {
  if (fpga.available()) {
    int byteFromFpga = fpga.read();

    Serial.print("Got: 0x");
    if (byteFromFpga < 16) {
      Serial.print("0");
    }
    Serial.print(byteFromFpga, HEX);

    Serial.print("  char: ");
    Serial.println((char)byteFromFpga);

    fpga.write(byteFromFpga);
    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
  }
}
