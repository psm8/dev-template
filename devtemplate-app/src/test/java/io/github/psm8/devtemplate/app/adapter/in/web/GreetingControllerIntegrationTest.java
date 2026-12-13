package io.github.psm8.devtemplate.app.adapter.in.web;

import static org.assertj.core.api.Assertions.assertThat;

import io.github.psm8.devtemplate.app.Application;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;

/** The whole app on a random port. Tagged "integration": runs under -Pintegration, next to Testcontainers tests. */
@Tag("integration")
@SpringBootTest(classes = Application.class, webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class GreetingControllerIntegrationTest {

    @Value("${local.server.port}")
    private int port;

    @Test
    void getGreeting_whenNameGiven_answersTheGreeting() throws Exception {
        HttpRequest request = HttpRequest.newBuilder(URI.create("http://localhost:" + port + "/greetings/Ada"))
                .build();

        HttpResponse<String> response = HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.ofString());

        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body()).isEqualTo("Hello, Ada!");
    }
}
