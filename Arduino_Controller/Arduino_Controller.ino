const int joystickX = A0;
const int joystickY = A1;

void setup() {
    Serial.begin(9600);
    Serial1.begin(9600);
}

void loop() {

    int xValue = analogRead(joystickX);
    int yValue = analogRead(joystickY);

    // Start marker
    Serial1.write(0xA5);

    // X coordinate
    Serial1.write((xValue >> 8) & 0x03);
    Serial1.write(xValue & 0xFF);

    // Y coordinate
    Serial1.write((yValue >> 8) & 0x03);
    Serial1.write(yValue & 0xFF);

    // USB debugging
    Serial.print("X: ");
    Serial.print(xValue);

    Serial.print("  Y: ");
    Serial.println(yValue);

    delay(50);
}