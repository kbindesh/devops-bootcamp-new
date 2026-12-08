package com.example.ci;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

class AppTest {
    @Test
    void testGreeting() {
        App app = new App();
        assertEquals("Maven CD Pipeline Deployed Successfully on Test EC2!", app.getGreeting());
    }

    @Test
    void testAdd() {
        App app = new App();
        assertEquals(30, app.add(12, 18));
    }
}
