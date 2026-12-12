package lk.medichannel.config;

import com.zaxxer.hikari.HikariDataSource;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.jdbc.DataSourceProperties;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;

/** Converts a hosted postgres:// URL into a JDBC datasource at startup. */
@Configuration
public class HerokuDatabaseConfig {

    @Bean
    @ConfigurationProperties("spring.datasource")
    public DataSourceProperties medichannelDataSourceProperties() {
        return new DataSourceProperties();
    }

    @Bean
    @ConfigurationProperties("spring.datasource.hikari")
    public HikariDataSource dataSource(
            @Qualifier("medichannelDataSourceProperties") DataSourceProperties properties,
            @Value("${NEON_DATABASE_URL:${DATABASE_URL:}}") String databaseUrl
    ) {
        if (databaseUrl != null && !databaseUrl.isBlank()) {
            applyHerokuUrl(properties, databaseUrl);
        }
        return properties.initializeDataSourceBuilder()
                .type(HikariDataSource.class)
                .build();
    }

    private void applyHerokuUrl(DataSourceProperties properties, String databaseUrl) {
        String normalized = databaseUrl
                .replaceFirst("^postgres://", "http://")
                .replaceFirst("^postgresql://", "http://");
        URI uri = URI.create(normalized);
        String userInfo = uri.getRawUserInfo();
        if (userInfo == null || !userInfo.contains(":")) {
            throw new IllegalStateException("DATABASE_URL must contain a username and password");
        }

        String[] credentials = userInfo.split(":", 2);
        String username = decode(credentials[0]);
        String password = decode(credentials[1]);
        String database = uri.getRawPath();
        if (database == null || database.length() < 2) {
            throw new IllegalStateException("DATABASE_URL must contain a database name");
        }

        String jdbcUrl = "jdbc:postgresql://"
                + uri.getHost()
                + (uri.getPort() > 0 ? ":" + uri.getPort() : "")
                + database
                + "?sslmode=require";

        properties.setUrl(jdbcUrl);
        properties.setUsername(username);
        properties.setPassword(password);
    }

    private String decode(String value) {
        return URLDecoder.decode(value, StandardCharsets.UTF_8);
    }
}
