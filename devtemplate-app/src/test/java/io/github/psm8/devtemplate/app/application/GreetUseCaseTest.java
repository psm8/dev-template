package io.github.psm8.devtemplate.app.application;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class GreetUseCaseTest {

    @Test
    void greet_paddedName_greetsTrimmedName() {
        assertThat(new GreetUseCase().greet("  Ada ").text()).isEqualTo("Hello, Ada!");
    }
}
