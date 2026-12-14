import java.io.File;
import java.io.IOException;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.UnrecoverableKeyException;

// Check the same signing inputs Gradle uses without printing their values.
class CheckSigning {
    public static void main(String[] args) throws Exception {
        KeyStore store;
        try {
            store = KeyStore.getInstance(new File(System.getenv("KEYSTORE_PATH")),
                    System.getenv("KEYSTORE_PASSWORD").toCharArray());
        } catch (IOException e) {
            fail("Cannot open release keystore. Check KEYSTORE_BASE64 and KEYSTORE_PASSWORD.");
            return;
        }

        String alias = System.getenv("KEY_ALIAS");
        if (!store.entryInstanceOf(alias, KeyStore.PrivateKeyEntry.class)) {
            fail("KEY_ALIAS does not identify a signing key in this keystore.");
        }
        try {
            if (!(store.getKey(alias, System.getenv("KEY_PASSWORD").toCharArray()) instanceof PrivateKey)) {
                fail("The selected entry is not a private signing key.");
            }
        } catch (UnrecoverableKeyException e) {
            fail("Keystore opened and alias found, but the key could not be unlocked. Check KEY_PASSWORD for this alias.");
        }
    }

    private static void fail(String message) {
        System.err.println("::error::" + message);
        System.exit(1);
    }
}
