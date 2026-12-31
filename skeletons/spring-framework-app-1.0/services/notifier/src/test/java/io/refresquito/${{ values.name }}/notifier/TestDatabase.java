package io.refresquito.${{ values.name }}.notifier;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;

import org.springframework.test.context.DynamicPropertyRegistry;
import org.testcontainers.DockerClientFactory;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.utility.DockerImageName;

/**
 * The PostgreSQL 18 of the tests: a container (Testcontainers), or where there is no Docker, as in the IDE of the
 * platform (devfile.yaml), the server of TEST_SERVICES_HOST, with a database of the tests made again in each run.
 */
final class TestDatabase {

    /** The host with PostgreSQL (postgres/postgres) and RabbitMQ (guest/guest); null: containers. */
    static final String HOST = System.getenv("TEST_SERVICES_HOST");

    private TestDatabase() {
    }

    static boolean active() {
        return HOST != null || DockerClientFactory.instance().isDockerAvailable();
    }

    /** Starts it and gives its address to Spring. */
    static void register(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> Started.URL);
        registry.add("spring.datasource.username", () -> HOST != null ? "postgres" : "notifier");
        registry.add("spring.datasource.password", () -> HOST != null ? "postgres" : "notifier");
    }

    /** Once for all the test classes. */
    private static final class Started {
        static final String URL = HOST != null ? again() : container();

        static String container() {
            PostgreSQLContainer<?> db = new PostgreSQLContainer<>(DockerImageName.parse(
                    System.getProperty("postgres.image", "docker.io/library/postgres:18-alpine")).asCompatibleSubstituteFor("postgres"))
                    .withDatabaseName("notifier").withUsername("notifier").withPassword("notifier");
            db.start();
            return db.getJdbcUrl();
        }

        static String again() {
            String server = "jdbc:postgresql://" + HOST + ":5432/";
            try (Connection c = DriverManager.getConnection(server + "postgres", "postgres", "postgres"); Statement s = c.createStatement()) {
                s.execute("DROP DATABASE IF EXISTS notifier_test WITH (FORCE)");
                s.execute("CREATE DATABASE notifier_test");
            } catch (SQLException e) {
                throw new IllegalStateException("No PostgreSQL for the tests at " + HOST, e);
            }
            return server + "notifier_test";
        }
    }
}
