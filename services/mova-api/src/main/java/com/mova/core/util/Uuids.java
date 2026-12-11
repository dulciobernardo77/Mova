package com.mova.core.util;

import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;

/**
 * UUIDv7 generator: time-ordered identifiers keep B-tree indexes dense, which matters a lot
 * for high-volume tables (activity samples, food logs, XP ledger).
 */
public final class Uuids {

    private Uuids() {
    }

    public static UUID v7() {
        long timestamp = System.currentTimeMillis() & 0xFFFF_FFFF_FFFFL;
        long msb = (timestamp << 16) | 0x7000L | (ThreadLocalRandom.current().nextLong() & 0x0FFFL);
        long lsb = (ThreadLocalRandom.current().nextLong() & 0x3FFF_FFFF_FFFF_FFFFL) | 0x8000_0000_0000_0000L;
        return new UUID(msb, lsb);
    }
}
