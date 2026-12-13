package io.github.psm8.devtemplate.app.adapter.in.web;

import io.github.psm8.devtemplate.app.application.GreetUseCase;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration(proxyBeanMethods = false)
public class WebConfig {

    @Bean
    GreetingController greetingController(GreetUseCase greetUseCase) {
        return new GreetingController(greetUseCase);
    }
}
