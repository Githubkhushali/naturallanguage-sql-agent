package com.example.demo.service;


import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.*;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestTemplate;
import com.example.demo.dto.AiSqlResponse;
import com.example.demo.dto.QueryRequest;

@Service
public class AiClientService {

    private final RestTemplate restTemplate = new RestTemplate();

    @Value("${ai.service.url}")
    private String aiServiceUrl;

    public AiSqlResponse generateSql(String question) {
        String url = aiServiceUrl + "/nl-to-sql";

        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);

        HttpEntity<QueryRequest> request = new HttpEntity<>(new QueryRequest(question), headers);
        ResponseEntity<AiSqlResponse> response = restTemplate.postForEntity(url, request, AiSqlResponse.class);

        if (!response.getStatusCode().is2xxSuccessful() || response.getBody() == null) {
            throw new RuntimeException("Failed to get SQL from AI service.");
        }
        return response.getBody();
    }
}
