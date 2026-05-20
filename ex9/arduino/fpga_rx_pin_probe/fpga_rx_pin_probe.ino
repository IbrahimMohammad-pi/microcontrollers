// Pin-level test for the FPGA UART RX wire.
// Arduino D11 -> resistor divider -> FPGA RX / port_in[23].
// FPGA GND -> Arduino GND.

const int FPGA_TX_PIN = 11;

void setup() {
  Serial.begin(115200);
  pinMode(FPGA_TX_PIN, OUTPUT);
  digitalWrite(FPGA_TX_PIN, HIGH);

  Serial.println("FPGA RX pin probe");
  Serial.println("D11 toggles once per second.");
}

void loop() {
  digitalWrite(FPGA_TX_PIN, HIGH);
  Serial.println("D11 HIGH");
  delay(1000);

  digitalWrite(FPGA_TX_PIN, LOW);
  Serial.println("D11 LOW");
  delay(1000);
}
