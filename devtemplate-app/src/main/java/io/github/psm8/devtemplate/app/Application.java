package io.github.psm8.devtemplate.app;

import io.github.psm8.devtemplate.app.adapter.in.web.WebConfig;
import io.github.psm8.devtemplate.app.application.UseCaseConfig;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.SpringBootConfiguration;
import org.springframework.boot.autoconfigure.EnableAutoConfiguration;
import org.springframework.context.annotation.Import;

@SpringBootConfiguration
@EnableAutoConfiguration
@Import({UseCaseConfig.class, WebConfig.class})
public class Application {

    public static void main(String[] args) {
        SpringApplication.run(Application.class, args);
    }
}
