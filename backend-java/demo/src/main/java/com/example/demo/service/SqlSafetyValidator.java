package com.example.demo.service;

import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Component
public class SqlSafetyValidator {

    private static final List<String> BLOCKED = List.of(
            "insert ", "update ", "delete ", "drop ", "alter ", "truncate ",
            "create ", "grant ", "revoke ", "comment ", "execute "
    );

    private static final Set<String> ALLOWED_TABLES = Set.of(
            "customers", "products", "orders", "order_items", "payments"
    );

    private static final Pattern TABLE_PATTERN =
            Pattern.compile("\\b(from|join)\\s+([a-zA-Z_][a-zA-Z0-9_]*)");

    public String validateAndNormalize(String sql) {

        if (sql == null || sql.isBlank()) {
            throw new IllegalArgumentException("SQL is empty.");
        }

        String safeSql = sql.trim();
        String normalized = safeSql.toLowerCase(Locale.ROOT);

        if (normalized.contains(";")) {
            throw new IllegalArgumentException("Semicolons are not allowed.");
        }

        // must start with SELECT
        if (!normalized.startsWith("select")) {
            throw new IllegalArgumentException("Only SELECT queries allowed.");
        }

        // block dangerous keywords
        for (String token : BLOCKED) {
            if (normalized.contains(token)) {
                throw new IllegalArgumentException("Blocked keyword: " + token);
            }
        }

        // block SQL comments
        if (normalized.contains("--") || normalized.contains("/*") || normalized.contains("*/")) {
            throw new IllegalArgumentException("SQL comments not allowed.");
        }

        Matcher matcher = TABLE_PATTERN.matcher(normalized);
        while (matcher.find()) {
            String table = matcher.group(2);
            if (!ALLOWED_TABLES.contains(table)) {
                throw new IllegalArgumentException("Table not allowed: " + table);
            }
        }

        // enforce limit
        if (!normalized.contains("limit")) {
            safeSql = safeSql + " LIMIT 100";
        }

        return safeSql;
    }
}
