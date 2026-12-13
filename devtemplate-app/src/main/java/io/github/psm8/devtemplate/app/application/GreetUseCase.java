package io.github.psm8.devtemplate.app.application;

import io.github.psm8.devtemplate.app.domain.Greeting;

public class GreetUseCase {

    public Greeting greet(String name) {
        return new Greeting(name.strip());
    }
}
