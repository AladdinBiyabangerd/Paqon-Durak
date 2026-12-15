package az.paqon.durak.identity;

import java.security.SecureRandom;

final class GuestNickname {
    private static final String PREFIX = "Paqon_";
    private static final String ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final int SUFFIX_LENGTH = 8;
    private static final SecureRandom RANDOM = new SecureRandom();

    private GuestNickname() {}

    static String generate() {
        StringBuilder name = new StringBuilder(PREFIX);
        for (int index = 0; index < SUFFIX_LENGTH; index++) {
            name.append(ALPHABET.charAt(RANDOM.nextInt(ALPHABET.length())));
        }
        return name.toString();
    }
}
