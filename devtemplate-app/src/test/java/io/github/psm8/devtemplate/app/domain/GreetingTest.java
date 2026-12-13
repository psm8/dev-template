package io.github.psm8.devtemplate.app.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatIllegalArgumentException;

import org.junit.jupiter.api.Test;

class GreetingTest {

    @Test
    void text_whenNameGiven_greetsByName() {
        Greeting greeting = new Greeting("Ada");

        assertThat(greeting.text()).isEqualTo("Hello, Ada!");
    }

    @Test
    void new_whenNameBlank_isRejected() {
        assertThatIllegalArgumentException().isThrownBy(() -> new Greeting(" "));
    }
}
