package io.github.psm8.devtemplate.app.adapter.in.web;

import io.github.psm8.devtemplate.app.application.GreetUseCase;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

@RestController
class GreetingController {

    private final GreetUseCase greetUseCase;

    GreetingController(GreetUseCase greetUseCase) {
        this.greetUseCase = greetUseCase;
    }

    @GetMapping("/greetings/{name}")
    String greet(@PathVariable String name) {
        return greetUseCase.greet(name).text();
    }
}
