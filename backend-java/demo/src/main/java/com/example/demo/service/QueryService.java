package com.example.demo.service;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import com.example.demo.dto.AiSqlResponse;
import com.example.demo.dto.QueryResponse;

import java.util.List;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class QueryService {

    private static final int MAX_LIMIT = 100;
    private static final Pattern REQUESTED_LIMIT_PATTERN =
            Pattern.compile("\\b(?:top|first|last|latest|show|list|limit)\\s+(\\d{1,4})\\b",
                    Pattern.CASE_INSENSITIVE);
    private static final Pattern SQL_LIMIT_PATTERN =
            Pattern.compile("\\blimit\\s+\\d+\\b", Pattern.CASE_INSENSITIVE);

    private final AiClientService aiClientService;
    private final SqlSafetyValidator sqlSafetyValidator;
    private final JdbcTemplate jdbcTemplate;

    public QueryService(AiClientService aiClientService,
            SqlSafetyValidator sqlSafetyValidator,
            JdbcTemplate jdbcTemplate) {
        this.aiClientService = aiClientService;
        this.sqlSafetyValidator = sqlSafetyValidator;
        this.jdbcTemplate = jdbcTemplate;
    }

    public QueryResponse runQuestion(String question) {
        long startedAt = System.currentTimeMillis();
        String generatedSql = "";
        String safeSql = "";

        try {
            AiSqlResponse ai = aiClientService.generateSql(question);
            generatedSql = ai.sql();

            safeSql = sqlSafetyValidator.validateAndNormalize(generatedSql);
            safeSql = applyRequestedLimit(safeSql, question);

            jdbcTemplate.setMaxRows(100);
            List<Map<String, Object>> rows = jdbcTemplate.queryForList(safeSql);

            logSuccess(question, safeSql, ai.notes(), rows.size());

            return new QueryResponse(
                    question,
                    safeSql,
                    ai.notes(),
                    System.currentTimeMillis() - startedAt,
                    rows.size(),
                    rows);
        } catch (RuntimeException e) {
            logFailure(question, safeSql.isBlank() ? generatedSql : safeSql, e.getMessage());
            throw e;
        }
    }

    public List<Map<String, Object>> getHistory() {
        return jdbcTemplate.queryForList(
                "SELECT id, question, sql_text, notes, row_count, status, error_message, created_at " +
                        "FROM query_history ORDER BY id DESC LIMIT 20");
    }

    private String applyRequestedLimit(String sql, String question) {
        Integer requestedLimit = extractRequestedLimit(question);
        if (requestedLimit == null) {
            return sql;
        }

        Matcher sqlLimitMatcher = SQL_LIMIT_PATTERN.matcher(sql);
        if (sqlLimitMatcher.find()) {
            return sqlLimitMatcher.replaceFirst("LIMIT " + requestedLimit);
        }

        return sql + " LIMIT " + requestedLimit;
    }

    private Integer extractRequestedLimit(String question) {
        Matcher matcher = REQUESTED_LIMIT_PATTERN.matcher(question);
        if (!matcher.find()) {
            return null;
        }

        int requested = Integer.parseInt(matcher.group(1));
        if (requested < 1) {
            return 1;
        }

        return Math.min(requested, MAX_LIMIT);
    }

    private void logSuccess(String question, String sql, String notes, int rowCount) {
        try {
            jdbcTemplate.update(
                    "INSERT INTO query_history (question, sql_text, notes, row_count, status) VALUES (?, ?, ?, ?, ?)",
                    question,
                    sql,
                    notes,
                    rowCount,
                    "SUCCESS");
        } catch (RuntimeException ignored) {
            // Query execution already succeeded; history logging must not break the user response.
        }
    }

    private void logFailure(String question, String sql, String errorMessage) {
        try {
            jdbcTemplate.update(
                    "INSERT INTO query_history (question, sql_text, row_count, status, error_message) VALUES (?, ?, ?, ?, ?)",
                    question,
                    sql == null ? "" : sql,
                    0,
                    "FAILED",
                    errorMessage);
        } catch (RuntimeException ignored) {
            // Preserve the original failure instead of replacing it with a logging failure.
        }
    }
}
