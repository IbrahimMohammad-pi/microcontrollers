#include <SoftwareSerial.h>

// Wire FPGA TX to Arduino D10.
// Also connect FPGA GND to Arduino GND.
const int FPGA_RX_PIN = 10;
const int UNUSED_TX_PIN = 11;

SoftwareSerial fpga(FPGA_RX_PIN, UNUSED_TX_PIN);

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

    digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
  }
}
