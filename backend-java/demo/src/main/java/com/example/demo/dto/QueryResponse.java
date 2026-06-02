package com.example.demo.dto;

import java.util.List;
import java.util.Map;

public record QueryResponse(
        String question,
        String sql,
        String notes,
        long durationMs,
        int rowCount,
        List<Map<String, Object>> rows
) {}
