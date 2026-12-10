package com.thehub;

import java.io.IOException;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Properties;

/**
 * Knows where the database is and opens connections to it.
 *
 * <p>Each setting comes from an environment variable first, then from db.properties in the
 * working folder, then from a default. The password has no default, so it is never in the code
 * or in Git.
 */
public final class Database {

    private static final Path PROPERTIES_FILE = Path.of("db.properties");
    private static final String DEFAULT_URL = "jdbc:postgresql://localhost:5432/hub_lab";
    private static final String DEFAULT_USER = "postgres";

    private final String url;
    private final String user;
    private final String password;

    public Database() {
        Properties file = readPropertiesFile();
        this.url = setting("HUB_DB_URL", file.getProperty("db.url"), DEFAULT_URL);
        this.user = setting("HUB_DB_USER", file.getProperty("db.user"), DEFAULT_USER);
        this.password = setting("HUB_DB_PASSWORD", file.getProperty("db.password"), null);
        if (password == null) {
            throw new IllegalStateException("No database password. Set HUB_DB_PASSWORD, or"
                    + " create " + PROPERTIES_FILE.toAbsolutePath()
                    + " from db.properties.example and fill in db.password.");
        }
    }

    /**
     * Package-private on purpose: only the DAOs in this package may hold a connection, and
     * they always close it. Code outside the package never sees one.
     */
    Connection getConnection() throws SQLException {
        return DriverManager.getConnection(url, user, password);
    }

    @Override
    public String toString() {
        return "Database[url=" + url + ", user=" + user + ", password=***]";
    }

    private static String setting(String environmentVariable, String fromFile,
            String fallback) {
        String fromEnvironment = System.getenv(environmentVariable);
        if (fromEnvironment != null && !fromEnvironment.isBlank()) {
            return fromEnvironment.strip();
        }
        if (fromFile != null && !fromFile.isBlank()) {
            return fromFile.strip();
        }
        return fallback;
    }

    private static Properties readPropertiesFile() {
        Properties properties = new Properties();
        if (!Files.exists(PROPERTIES_FILE)) {
            return properties;
        }
        try (Reader reader = Files.newBufferedReader(PROPERTIES_FILE)) {
            properties.load(reader);
            return properties;
        } catch (IOException e) {
            throw new IllegalStateException("Could not read " + PROPERTIES_FILE.toAbsolutePath(),
                    e);
        }
    }
}
