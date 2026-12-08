package com.example.ci;

public class App {
    public String getGreeting() {
        return "Maven CD Pipeline Deployed Successfully on Test EC2!";
    }

    public int add(int a, int b) {
        return a + b;
    }

    public static void main(String[] args) {
        System.out.println(new App().getGreeting());
    }
}
