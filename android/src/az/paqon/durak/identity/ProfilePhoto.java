package az.paqon.durak.identity;

import android.content.ContentResolver;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.ImageDecoder;
import android.net.Uri;
import android.os.Build;
import android.util.Base64;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;

final class ProfilePhoto {
    private static final int SIZE = 128;

    static String read(ContentResolver resolver, Uri uri) throws IOException {
        if (!ContentResolver.SCHEME_CONTENT.equals(uri.getScheme())) {
            throw new IOException("Expected a gallery image");
        }
        Bitmap source;
        if (Build.VERSION.SDK_INT >= 28) {
            source = ImageDecoder.decodeBitmap(ImageDecoder.createSource(resolver, uri),
                    (decoder, info, input) -> {
                        decoder.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
                        decoder.setTargetSampleSize(sample(info.getSize().getWidth(), info.getSize().getHeight()));
                    });
        } else {
            BitmapFactory.Options options = new BitmapFactory.Options();
            options.inJustDecodeBounds = true;
            try (InputStream stream = resolver.openInputStream(uri)) {
                BitmapFactory.decodeStream(stream, null, options);
            }
            options.inSampleSize = sample(options.outWidth, options.outHeight);
            options.inJustDecodeBounds = false;
            try (InputStream stream = resolver.openInputStream(uri)) {
                source = BitmapFactory.decodeStream(stream, null, options);
            }
        }
        if (source == null) throw new IOException("Unsupported image");
        int size = Math.min(source.getWidth(), source.getHeight());
        Bitmap crop = Bitmap.createBitmap(source, (source.getWidth() - size) / 2,
                (source.getHeight() - size) / 2, size, size);
        Bitmap photo = Bitmap.createScaledBitmap(crop, SIZE, SIZE, true);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        if (!photo.compress(Bitmap.CompressFormat.JPEG, 88, out)) throw new IOException("JPEG failed");
        return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP);
    }

    private static int sample(int w, int h) {
        if (w <= 0 || h <= 0 || Math.max(w, h) > 32768) throw new IllegalArgumentException("Invalid dimensions");
        return Math.max(1, Integer.highestOneBit(Math.max(w, h) / 512));
    }
}
