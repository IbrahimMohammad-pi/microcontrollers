/*
  FPGA UART monitor for Exercise 9.

  Default wiring, from the Arduino Uno point of view:

    FPGA port_out[24]  -> Arduino D10  (Arduino RX from FPGA TX)
    Arduino D11        -> level shifter/divider -> FPGA port_in[23]
    FPGA GND           -> Arduino GND

  UART format must match User_Peripheral.sv:

    9600 baud, 8 data bits, no parity, 1 stop bit.

  Open the Arduino Serial Monitor at 115200 baud. Any byte received from the
  FPGA is printed as hex and, when printable, as an ASCII character. The board
  LED toggles on each received FPGA byte, which is useful when the Serial
  Monitor is not open.

  TX-only FPGA bring-up:
    Leave ECHO_RECEIVED_BYTES false. Press a keypad key or send a startup test
    byte from the FPGA. You should see the byte printed here.

  Later RX testing:
    Set ECHO_RECEIVED_BYTES true to send each FPGA byte back, or set
    FORWARD_USB_INPUT_TO_FPGA true to type bytes into the Serial Monitor and
    forward them to the FPGA. Keep the Arduino TX -> FPGA RX voltage-shifted
    down to 3.3 V.
*/

#include <SoftwareSerial.h>

const uint8_t ARDUINO_RX_FROM_FPGA_TX_PIN = 10;
const uint8_t ARDUINO_TX_TO_FPGA_RX_PIN   = 11;
const uint32_t FPGA_UART_BAUD             = 9600;
const uint32_t USB_SERIAL_BAUD            = 115200;

const bool ECHO_RECEIVED_BYTES = false;
const bool FORWARD_USB_INPUT_TO_FPGA = false;
const bool PRINT_RX_PIN_LEVEL = true;

SoftwareSerial fpgaSerial(ARDUINO_RX_FROM_FPGA_TX_PIN,
                          ARDUINO_TX_TO_FPGA_RX_PIN);

uint32_t receivedCount = 0;
uint32_t lastRxLevelPrintMs = 0;
bool ledState = false;

void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
  digitalWrite(LED_BUILTIN, LOW);

  Serial.begin(USB_SERIAL_BAUD);
  fpgaSerial.begin(FPGA_UART_BAUD);

  Serial.println();
  Serial.println(F("Exercise 9 FPGA UART monitor"));
  Serial.println(F("USB Serial: 115200 baud"));
  Serial.println(F("FPGA UART: 9600 baud, 8N1"));
  Serial.println(F("Waiting for bytes from FPGA TX..."));
  Serial.println(F("USB forwarding is off for TX-only bring-up."));
  Serial.println(F("RX pin level prints once per second; idle should be HIGH."));
}

void loop() {
  while (fpgaSerial.available() > 0) {
    uint8_t value = static_cast<uint8_t>(fpgaSerial.read());

    receivedCount++;
    toggleReceiveLed();
    printReceivedByte(value);

    if (ECHO_RECEIVED_BYTES) {
      fpgaSerial.write(value);
    }
  }

  if (FORWARD_USB_INPUT_TO_FPGA) {
    while (Serial.available() > 0) {
      uint8_t value = static_cast<uint8_t>(Serial.read());
      fpgaSerial.write(value);

      Serial.print(F("USB -> FPGA 0x"));
      printHexByte(value);
      Serial.println();
    }
  }

  if (PRINT_RX_PIN_LEVEL && millis() - lastRxLevelPrintMs >= 1000) {
    lastRxLevelPrintMs = millis();
    Serial.print(F("Arduino D10 RX level: "));
    Serial.println(digitalRead(ARDUINO_RX_FROM_FPGA_TX_PIN) ? F("HIGH") : F("LOW"));
  }
}

void toggleReceiveLed() {
  ledState = !ledState;
  digitalWrite(LED_BUILTIN, ledState ? HIGH : LOW);
}

void printReceivedByte(uint8_t value) {
  Serial.print(F("FPGA -> Arduino #"));
  Serial.print(receivedCount);
  Serial.print(F(" 0x"));
  printHexByte(value);
  Serial.print(F(" "));

  if (value >= 32 && value <= 126) {
    Serial.print(F("'"));
    Serial.print(static_cast<char>(value));
    Serial.print(F("'"));
  }
  else {
    Serial.print(F("(non-printable)"));
  }

  Serial.println();
}

void printHexByte(uint8_t value) {
  if (value < 0x10) {
    Serial.print(F("0"));
  }
  Serial.print(value, HEX);
}
