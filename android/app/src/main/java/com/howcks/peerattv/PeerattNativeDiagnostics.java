package com.howcks.peerattv;

import android.content.Context;
import android.util.Log;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.FilenameFilter;
import java.io.IOException;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Persistent diagnostics shared by the Flutter process and the :kodi process.
 *
 * Java errors are written as small JSON files. The native library writes
 * crash-*.log files from a signal handler. Reads are non-destructive and the
 * Flutter side de-duplicates by file name, so a crash is not lost if the app
 * dies before the MethodChannel response is delivered.
 */
public final class PeerattNativeDiagnostics {
    private static final String TAG = "PeerattVDiagnostics";
    private static final String DIRECTORY_NAME = "peerattv_diagnostics";
    private static final int MAX_FILES = 200;

    private static boolean initialized = false;
    private static boolean nativeReady = false;
    private static Thread.UncaughtExceptionHandler javaExceptionHandler;

    private PeerattNativeDiagnostics() {
    }

    /** Loads the small native library and installs Java/native crash handlers. */
    public static synchronized void initialize(Context context) {
        final Context app = context.getApplicationContext();
        installJavaExceptionHandler(app);
        if (initialized) {
            return;
        }
        initialized = true;
        try {
            System.loadLibrary("peerattv_diagnostics");
            nativeInitialize(directory(app).getAbsolutePath());
            nativeReady = true;
            record(app, "info", "native", "Handler nativo de sinais instalado.");
        } catch (LinkageError error) {
            final String cause = "Não foi possível carregar a biblioteca de diagnóstico nativo: "
                    + error;
            final boolean optionalMissing = cause.contains("not found");
            record(app, optionalMissing ? "info" : "error",
                    optionalMissing ? "native_library_optional" : "native_library",
                    optionalMissing
                            ? "Diagnóstico nativo opcional indisponível neste build; erros Java continuam ativos."
                            : cause,
                    stackTrace(error));
        } catch (RuntimeException error) {
            record(app, "error", "native_library",
                    "Falha ao inicializar o diagnóstico nativo: " + error,
                    stackTrace(error));
        }
    }

    public static synchronized boolean isNativeReady() {
        return nativeReady;
    }

    private static native void nativeInitialize(String directory);

    /** Records an application/Java event without throwing into the caller. */
    public static void record(Context context, String severity, String operation,
                              String message) {
        record(context, severity, operation, message, null);
    }

    public static synchronized void record(Context context, String severity,
                                           String operation, String message,
                                           String details) {
        final Context app = context.getApplicationContext();
        final File directory = directory(app);
        if (!directory.exists() && !directory.mkdirs()) {
            Log.e(TAG, "Unable to create diagnostics directory");
            return;
        }
        try {
            final JSONObject event = new JSONObject();
            event.put("timestamp", System.currentTimeMillis());
            event.put("severity", severity == null ? "error" : severity);
            event.put("operation", operation == null ? "unknown" : operation);
            event.put("message", message == null ? "Erro sem mensagem." : message);
            event.put("details", details == null ? "" : details);
            event.put("source", "java");

            // Write a temporary file and rename it atomically. A reader can
            // therefore never observe a partially-written JSON event.
            final File temporary = File.createTempFile("event-", ".tmp", directory);
            writeFile(temporary, event.toString() + "\n");
            final String finalName = temporary.getName().replaceFirst("\\.tmp$", ".json");
            final File destination = new File(directory, finalName);
            if (!temporary.renameTo(destination)) {
                if (!temporary.delete()) {
                    Log.w(TAG, "Unable to remove temporary diagnostics file");
                }
                throw new IOException("Unable to publish diagnostics event");
            }
            prune(directory);
        } catch (Exception error) {
            // Logging must never recursively trigger the uncaught handler.
            Log.e(TAG, "Unable to persist diagnostics event", error);
        }
    }

    /** Returns all persisted events; callers must de-duplicate by id. */
    public static List<Map<String, Object>> readDiagnostics(Context context) {
        final List<Map<String, Object>> events = new ArrayList<>();
        final File directory = directory(context.getApplicationContext());
        final File[] eventFiles = directory.listFiles(new FilenameFilter() {
            @Override
            public boolean accept(File dir, String name) {
                return name.startsWith("event-") && name.endsWith(".json");
            }
        });
        if (eventFiles != null) {
            for (File file : eventFiles) {
                try {
                    events.add(readEvent(file));
                } catch (Exception error) {
                    events.add(invalidFileEvent(file, error));
                }
            }
        }

        final File[] crashFiles = directory.listFiles(new FilenameFilter() {
            @Override
            public boolean accept(File dir, String name) {
                return name.startsWith("crash-") && name.endsWith(".log");
            }
        });
        if (crashFiles != null) {
            for (File file : crashFiles) {
                try {
                    events.add(readCrash(file));
                } catch (Exception error) {
                    events.add(invalidFileEvent(file, error));
                }
            }
        }
        Collections.sort(events, new Comparator<Map<String, Object>>() {
            @Override
            public int compare(Map<String, Object> left, Map<String, Object> right) {
                final long leftTime = ((Number) left.get("timestamp")).longValue();
                final long rightTime = ((Number) right.get("timestamp")).longValue();
                return Long.compare(leftTime, rightTime);
            }
        });
        return events;
    }

    /** Deletes persisted events after the user explicitly clears the screen. */
    public static synchronized void clear(Context context) {
        final File directory = directory(context.getApplicationContext());
        final File[] files = directory.listFiles();
        if (files == null) {
            return;
        }
        for (File file : files) {
            final String name = file.getName();
            if ((name.startsWith("event-") && name.endsWith(".json"))
                    || (name.startsWith("crash-") && name.endsWith(".log"))) {
                if (!file.delete()) {
                    Log.w(TAG, "Unable to delete diagnostics file: " + name);
                }
            }
        }
    }

    /** Last error for the native Kodi overlay; null means no recorded error. */
    public static String getLastError(Context context) {
        final List<Map<String, Object>> events = readDiagnostics(context);
        for (int index = events.size() - 1; index >= 0; index--) {
            final Map<String, Object> event = events.get(index);
            final String severity = String.valueOf(event.get("severity"));
            if ("error".equals(severity) || "crash".equals(severity)) {
                return String.valueOf(event.get("message"));
            }
        }
        return null;
    }

    private static Map<String, Object> readEvent(File file) throws IOException, JSONException {
        final JSONObject object = new JSONObject(readFile(file));
        final Map<String, Object> event = new HashMap<>();
        event.put("id", file.getName());
        event.put("timestamp", object.optLong("timestamp", file.lastModified()));
        event.put("severity", object.optString("severity", "error"));
        event.put("operation", object.optString("operation", "java"));
        event.put("message", object.optString("message", "Evento inválido."));
        event.put("details", object.optString("details", ""));
        event.put("source", object.optString("source", "java"));
        return event;
    }

    private static Map<String, Object> readCrash(File file) throws IOException {
        final String report = readFile(file);
        final Map<String, Object> event = new HashMap<>();
        final String signal = value(report, "signal=", "SIGUNKNOWN");
        final String signalNumber = value(report, "signal_number=", "?");
        final long timestamp = parseLong(value(report, "timestamp_epoch_ms=", ""),
                file.lastModified());
        event.put("id", file.getName());
        event.put("timestamp", timestamp);
        event.put("severity", "crash");
        event.put("operation", "native_signal");
        event.put("message", "Crash nativo: " + signal + " (sinal " + signalNumber + ")");
        event.put("details", report);
        event.put("source", "native");
        return event;
    }

    private static Map<String, Object> invalidFileEvent(File file, Exception error) {
        final Map<String, Object> event = new HashMap<>();
        event.put("id", file.getName());
        event.put("timestamp", file.lastModified());
        event.put("severity", "error");
        event.put("operation", "diagnostics_store");
        event.put("message", "Registro de diagnóstico inválido: " + error);
        event.put("details", file.getName());
        event.put("source", "java");
        return event;
    }

    private static String value(String text, String key, String fallback) {
        final String[] lines = text.split("\\n");
        for (String line : lines) {
            if (line.startsWith(key)) {
                return line.substring(key.length()).trim();
            }
        }
        return fallback;
    }

    private static long parseLong(String value, long fallback) {
        try {
            return Long.parseLong(value);
        } catch (NumberFormatException ignored) {
            return fallback;
        }
    }

    private static File directory(Context context) {
        File base = context.getFilesDir();
        if (base == null) {
            base = context.getCacheDir();
        }
        return new File(base, DIRECTORY_NAME);
    }

    private static String readFile(File file) throws IOException {
        try (FileInputStream input = new FileInputStream(file);
             ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            final byte[] buffer = new byte[4096];
            int count;
            while ((count = input.read(buffer)) != -1) {
                output.write(buffer, 0, count);
            }
            return new String(output.toByteArray(), StandardCharsets.UTF_8);
        }
    }

    private static void writeFile(File file, String text) throws IOException {
        try (FileOutputStream output = new FileOutputStream(file)) {
            output.write(text.getBytes(StandardCharsets.UTF_8));
            try {
                output.getFD().sync();
            } catch (IOException ignored) {
                // The close still persists the event on filesystems that do
                // not support fsync for app-private files.
            }
        }
    }

    private static void prune(File directory) {
        final File[] files = directory.listFiles((dir, name) ->
                (name.startsWith("event-") && name.endsWith(".json"))
                        || (name.startsWith("crash-") && name.endsWith(".log")));
        if (files == null || files.length <= MAX_FILES) {
            return;
        }
        Arrays.sort(files, new Comparator<File>() {
            @Override
            public int compare(File left, File right) {
                return Long.compare(left.lastModified(), right.lastModified());
            }
        });
        for (int index = 0; index < files.length - MAX_FILES; index++) {
            if (!files[index].delete()) {
                Log.w(TAG, "Unable to prune diagnostics file: " + files[index].getName());
            }
        }
    }

    private static void installJavaExceptionHandler(Context context) {
        final Context app = context.getApplicationContext();
        final Thread.UncaughtExceptionHandler current =
                Thread.getDefaultUncaughtExceptionHandler();
        if (current == javaExceptionHandler) {
            return;
        }
        final Thread.UncaughtExceptionHandler previous = current;
        final Thread.UncaughtExceptionHandler handler = (thread, error) -> {
            record(app, "crash", "java_uncaught",
                    "Exceção não tratada em " + thread.getName() + ": " + error,
                    stackTrace(error));
            if (previous != null) {
                previous.uncaughtException(thread, error);
            }
        };
        javaExceptionHandler = handler;
        Thread.setDefaultUncaughtExceptionHandler(handler);
    }

    private static String stackTrace(Throwable error) {
        final StringWriter output = new StringWriter();
        error.printStackTrace(new PrintWriter(output));
        return output.toString();
    }
}
