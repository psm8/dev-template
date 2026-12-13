package io.github.psm8.devtemplate.app.adapter.in.web;

import static org.assertj.core.api.Assertions.assertThat;

import io.github.psm8.devtemplate.app.application.GreetUseCase;
import org.junit.jupiter.api.Test;

class GreetingControllerTest {

    @Test
    void greet_whenNameGiven_returnsTheGreetingText() {
        GreetingController controller = new WebConfig().greetingController(new GreetUseCase());

        assertThat(controller.greet("Ada")).isEqualTo("Hello, Ada!");
    }
}
