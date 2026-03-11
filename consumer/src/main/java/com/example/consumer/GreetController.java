package com.example.consumer;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.reactive.function.client.WebClient;

import java.util.HashMap;
import java.util.Map;

@RestController
public class GreetController {

    private final WebClient webClient;
    private final String providerUrl;

    public GreetController(WebClient webClient,
                           @Value("${provider.url:http://localhost:8081}") String providerUrl) {
        this.webClient = webClient;
        this.providerUrl = providerUrl;
    }

    @SuppressWarnings("unchecked")
    @GetMapping("/api/greet")
    public Map<String, Object> greet(@RequestParam(defaultValue = "World") String name) {
        Map<String, Object> providerResponse = webClient.get()
                .uri(providerUrl + "/api/hello?name={name}", name)
                .retrieve()
                .bodyToMono(Map.class)
                .block();

        Map<String, Object> response = new HashMap<>();
        response.put("message", "Greeting from consumer for " + name);
        response.put("from", "consumer");
        response.put("provider_response", providerResponse);
        return response;
    }
}
