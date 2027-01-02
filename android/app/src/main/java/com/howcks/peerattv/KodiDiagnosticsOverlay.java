package com.howcks.peerattv;

import android.content.Context;
import android.graphics.Color;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
import android.view.Gravity;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.util.Locale;

/**
 * Overlay leve dentro da Activity nativa do Kodi.
 *
 * Não usa SYSTEM_ALERT_WINDOW: o view é anexado ao content da própria Activity,
 * portanto não depende de uma permissão especial nem de outro processo.
 */
public final class KodiDiagnosticsOverlay extends FrameLayout {
    private static final String TAG = "PeerattVKodiDiagnostics";

    private final Handler handler = new Handler(Looper.getMainLooper());
    private final TextView statusView;
    private final TextView detailsView;
    private final long startedAt = SystemClock.elapsedRealtime();

    private final Context applicationContext;
    private String status = "Iniciando";
    private String lastError = "Nenhum erro registrado.";
    private boolean disposed = false;
    private int tickerCount = 0;

    private final Runnable ticker = new Runnable() {
        @Override
        public void run() {
            tickerCount++;
            if (tickerCount % 5 == 0) {
                final String persistedError =
                        PeerattNativeDiagnostics.getLastError(applicationContext);
                if (persistedError != null) {
                    lastError = persistedError;
                }
            }
            updateViews();
            if (!disposed) {
                handler.postDelayed(this, 1000);
            }
        }
    };

    public KodiDiagnosticsOverlay(Context context) {
        super(context);
        applicationContext = context.getApplicationContext();
        setLayoutParams(new FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP | Gravity.END));
        setPadding(dp(12), dp(10), dp(12), dp(10));
        setBackgroundColor(0xB0000000);
        setElevation(dp(8));
        setClickable(false);
        setFocusable(false);

        LinearLayout content = new LinearLayout(context);
        content.setOrientation(LinearLayout.VERTICAL);

        statusView = new TextView(context);
        statusView.setTextColor(Color.WHITE);
        statusView.setTextSize(13);

        detailsView = new TextView(context);
        detailsView.setTextColor(0xFFFFD180);
        detailsView.setTextSize(11);
        detailsView.setMaxLines(4);

        content.addView(statusView);
        content.addView(detailsView);
        addView(content);

        final String persistedError = PeerattNativeDiagnostics.getLastError(applicationContext);
        if (persistedError != null) {
            lastError = persistedError;
        }
        updateViews();
        handler.postDelayed(ticker, 1000);
    }

    public void showStatus(String newStatus, String error) {
        status = newStatus == null || newStatus.isEmpty() ? "Inativo" : newStatus;
        if (error != null && !error.isEmpty()) {
            lastError = error;
        }
        updateViews();
    }

    public void showError(String cause) {
        status = "Erro";
        lastError = cause == null || cause.isEmpty() ? "Causa desconhecida." : cause;
        PeerattNativeDiagnostics.record(
                applicationContext, "error", "kodi_overlay", lastError);
        Log.e(TAG, lastError);
        updateViews();
    }

    private void updateViews() {
        if (disposed) {
            return;
        }
        long seconds = (SystemClock.elapsedRealtime() - startedAt) / 1000;
        statusView.setText(String.format(
                Locale.US,
                "Kodi • %s\nTempo: %02d:%02d:%02d",
                status,
                seconds / 3600,
                (seconds % 3600) / 60,
                seconds % 60));
        detailsView.setText("Último erro: " + lastError);
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    @Override
    protected void onDetachedFromWindow() {
        disposed = true;
        handler.removeCallbacks(ticker);
        super.onDetachedFromWindow();
    }
}
