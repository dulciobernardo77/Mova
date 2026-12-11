package com.mova;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;

/**
 * MOVA API entry point.
 *
 * <p>The application is a modular monolith: every bounded context lives in its own
 * top-level package ({@code identity}, {@code profile}, {@code nutrition}, {@code training},
 * ...). Modules must talk to each other through published services or domain events, never
 * by reaching into another module's repositories.
 */
@SpringBootApplication
@ConfigurationPropertiesScan
public class MovaApiApplication {

    public static void main(String[] args) {
        SpringApplication.run(MovaApiApplication.class, args);
    }
}
