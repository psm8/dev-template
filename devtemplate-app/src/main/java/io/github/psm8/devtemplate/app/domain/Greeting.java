package io.github.psm8.devtemplate.app.domain;

public record Greeting(String name) {

    public Greeting {
        if (name == null || name.isBlank()) {
            throw new IllegalArgumentException("name must not be blank");
        }
    }

    public String text() {
        return "Hello, " + name + "!";
    }
}
