package io.github.psm8.devtemplate.app.application;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration(proxyBeanMethods = false)
public class UseCaseConfig {

    @Bean
    GreetUseCase greetUseCase() {
        return new GreetUseCase();
    }
}
