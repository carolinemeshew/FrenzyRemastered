#include <SoftwareSerial.h>

// SoftwareSerial constructor: (RX pin, TX pin)
SoftwareSerial joystickSerial(10, 11);

const int joystickX = A0;
const int joystickY = A1;

const byte START_MARKER = 0xA5;

void setup() {
    // USB serial monitor
    Serial.begin(9600);

    // UART connection intended for the DE1-SoC
    joystickSerial.begin(9600);
}

void loop() {

    // Read joystick
    int xValue = analogRead(joystickX);
    int yValue = analogRead(joystickY);

    // Send packet start marker
    joystickSerial.write(START_MARKER);

    // Send X coordinate (10 bits)
    joystickSerial.write((xValue >> 8) & 0x03);
    joystickSerial.write(xValue & 0xFF);

    // Send Y coordinate (10 bits)
    joystickSerial.write((yValue >> 8) & 0x03);
    joystickSerial.write(yValue & 0xFF);

    // Display readings over USB
    Serial.print("X: ");
    Serial.print(xValue);

    Serial.print("   Y: ");
    Serial.println(yValue);

    delay(50);
}