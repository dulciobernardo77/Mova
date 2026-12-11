package com.mova.core.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Market defaults applied when a client does not specify locale/region.
 * Angola first, because that is where MOVA launches.
 */
@ConfigurationProperties(prefix = "mova.defaults")
public record DefaultsProperties(String region, String locale) {
}
