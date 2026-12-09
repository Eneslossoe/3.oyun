package org.losso.services;

import android.app.Activity;
import android.content.Context;
import android.text.TextUtils;
import android.util.Base64;
import android.util.Log;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.PurchasesUpdatedListener;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import com.google.android.ump.ConsentDebugSettings;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.security.KeyFactory;
import java.security.PublicKey;
import java.security.Signature;
import java.security.spec.X509EncodedKeySpec;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Losso-i Ludus mağaza / reklam köprüsü.
 *
 * Google Play Billing (tek seferlik ürünler + abonelik), AdMob ödüllü reklam ve
 * UMP onay formu. Hiçbir sonuç taklit edilmez: her olay yalnızca ilgili Google
 * SDK geri çağrısından gelir. Satın alma imzası, Play Console'daki lisans
 * anahtarıyla (Base64 RSA) cihazda doğrulanır; anahtar verilmemişse satın alma
 * "verified=false" olarak bildirilir ve oyun ödül vermez.
 */
public class LossoServices extends GodotPlugin implements PurchasesUpdatedListener {
    private static final String TAG = "LossoServices";

    private BillingClient billing;
    private boolean billingConnecting = false;
    private String licenseKey = "";
    private String pendingProduct = "";
    private final Map<String, ProductDetails> products = new HashMap<>();

    private ConsentInformation consent;
    private boolean adsInitStarted = false;
    private boolean adsReady = false;
    private RewardedAd rewarded;
    private boolean rewardLoading = false;
    private boolean rewardEarned = false;

    public LossoServices(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "LossoServices";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("billing_ready"));
        s.add(new SignalInfo("billing_unavailable", Integer.class, String.class));
        s.add(new SignalInfo("products_loaded", String.class));
        s.add(new SignalInfo("purchase_update", String.class));
        s.add(new SignalInfo("purchase_failed", String.class, Integer.class, String.class));
        s.add(new SignalInfo("acknowledge_result", String.class, Boolean.class, String.class));
        s.add(new SignalInfo("consume_result", String.class, Boolean.class, String.class));
        s.add(new SignalInfo("purchases_restored", String.class, Boolean.class));
        s.add(new SignalInfo("consent_finished", Boolean.class, String.class));
        s.add(new SignalInfo("ads_ready"));
        s.add(new SignalInfo("ad_loaded"));
        s.add(new SignalInfo("ad_load_failed", Integer.class, String.class));
        s.add(new SignalInfo("ad_reward_earned", String.class, Integer.class));
        s.add(new SignalInfo("ad_closed", Boolean.class));
        s.add(new SignalInfo("ad_show_failed", Integer.class, String.class));
        return s;
    }

    private void emit(String name, Object... args) {
        try {
            emitSignal(name, args);
        } catch (Throwable t) {
            Log.e(TAG, "emit " + name, t);
        }
    }

    private Context ctx() {
        Activity a = getActivity();
        return a != null ? a.getApplicationContext() : null;
    }

    // ------------------------------------------------------------------ Billing

    @UsedByGodot
    public void billingStart(String base64LicenseKey) {
        licenseKey = base64LicenseKey == null ? "" : base64LicenseKey.trim();
        Context c = ctx();
        if (c == null) {
            emit("billing_unavailable", -100, "no activity");
            return;
        }
        if (billing == null) {
            billing = BillingClient.newBuilder(c)
                    .setListener(this)
                    .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                    .enableAutoServiceReconnection()
                    .build();
        }
        if (billing.isReady()) {
            emit("billing_ready");
            return;
        }
        if (billingConnecting) return;
        billingConnecting = true;
        billing.startConnection(new BillingClientStateListener() {
            @Override
            public void onBillingSetupFinished(BillingResult r) {
                billingConnecting = false;
                if (r.getResponseCode() == BillingClient.BillingResponseCode.OK) emit("billing_ready");
                else emit("billing_unavailable", r.getResponseCode(), r.getDebugMessage());
            }

            @Override
            public void onBillingServiceDisconnected() {
                billingConnecting = false;
            }
        });
    }

    @UsedByGodot
    public boolean billingIsReady() {
        return billing != null && billing.isReady();
    }

    /** type: "inapp" veya "subs". Sonuç products_loaded(JSON) ile gelir. */
    @UsedByGodot
    public void queryProducts(String[] ids, String type) {
        if (!billingIsReady() || ids == null || ids.length == 0) {
            emit("products_loaded", "{\"ok\":false,\"type\":\"" + type + "\",\"products\":[],\"unfetched\":[]}");
            return;
        }
        final String ptype = "subs".equals(type) ? BillingClient.ProductType.SUBS : BillingClient.ProductType.INAPP;
        List<QueryProductDetailsParams.Product> list = new ArrayList<>();
        for (String id : ids) {
            if (TextUtils.isEmpty(id)) continue;
            list.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(ptype).build());
        }
        if (list.isEmpty()) return;
        billing.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build(), (r, res) -> {
            JSONObject out = new JSONObject();
            JSONArray arr = new JSONArray();
            JSONArray miss = new JSONArray();
            try {
                boolean ok = r.getResponseCode() == BillingClient.BillingResponseCode.OK;
                if (ok && res != null) {
                    for (ProductDetails pd : res.getProductDetailsList()) {
                        products.put(pd.getProductId(), pd);
                        arr.put(productJson(pd));
                    }
                    for (Object u : res.getUnfetchedProductList()) miss.put(String.valueOf(u));
                }
                out.put("ok", ok);
                out.put("code", r.getResponseCode());
                out.put("message", r.getDebugMessage());
                out.put("type", type);
                out.put("products", arr);
                out.put("unfetched", miss);
            } catch (JSONException e) {
                Log.e(TAG, "products json", e);
            }
            emit("products_loaded", out.toString());
        });
    }

    private static String baseOfferToken(ProductDetails pd) {
        List<ProductDetails.SubscriptionOfferDetails> offers = pd.getSubscriptionOfferDetails();
        if (offers == null || offers.isEmpty()) return null;
        for (ProductDetails.SubscriptionOfferDetails o : offers) {
            if (o.getOfferId() == null) return o.getOfferToken();
        }
        return offers.get(0).getOfferToken();
    }

    private static JSONObject productJson(ProductDetails pd) throws JSONException {
        JSONObject o = new JSONObject();
        o.put("id", pd.getProductId());
        o.put("type", pd.getProductType());
        o.put("title", pd.getTitle());
        o.put("name", pd.getName());
        o.put("description", pd.getDescription());
        ProductDetails.OneTimePurchaseOfferDetails one = pd.getOneTimePurchaseOfferDetails();
        if (one != null) {
            o.put("price", one.getFormattedPrice());
            o.put("price_micros", one.getPriceAmountMicros());
            o.put("currency", one.getPriceCurrencyCode());
        }
        List<ProductDetails.SubscriptionOfferDetails> subs = pd.getSubscriptionOfferDetails();
        if (subs != null && !subs.isEmpty()) {
            ProductDetails.SubscriptionOfferDetails base = subs.get(0);
            for (ProductDetails.SubscriptionOfferDetails s : subs) if (s.getOfferId() == null) base = s;
            List<ProductDetails.PricingPhase> ph = base.getPricingPhases().getPricingPhaseList();
            if (!ph.isEmpty()) {
                ProductDetails.PricingPhase last = ph.get(ph.size() - 1);
                o.put("price", last.getFormattedPrice());
                o.put("price_micros", last.getPriceAmountMicros());
                o.put("currency", last.getPriceCurrencyCode());
                o.put("period", last.getBillingPeriod());
            }
        }
        return o;
    }

    @UsedByGodot
    public void purchase(String productId) {
        final Activity a = getActivity();
        if (a == null || !billingIsReady()) {
            emit("purchase_failed", productId, -1, "billing not ready");
            return;
        }
        ProductDetails pd = products.get(productId);
        if (pd == null) {
            emit("purchase_failed", productId, -2, "product not loaded");
            return;
        }
        BillingFlowParams.ProductDetailsParams.Builder b =
                BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(pd);
        if (BillingClient.ProductType.SUBS.equals(pd.getProductType())) {
            String tok = baseOfferToken(pd);
            if (tok == null) {
                emit("purchase_failed", productId, -3, "no subscription offer");
                return;
            }
            b.setOfferToken(tok);
        }
        final BillingFlowParams params = BillingFlowParams.newBuilder()
                .setProductDetailsParamsList(Collections.singletonList(b.build())).build();
        pendingProduct = productId;
        a.runOnUiThread(() -> {
            BillingResult r = billing.launchBillingFlow(a, params);
            if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) {
                emit("purchase_failed", productId, r.getResponseCode(), r.getDebugMessage());
            }
        });
    }

    @Override
    public void onPurchasesUpdated(BillingResult r, List<Purchase> list) {
        int code = r.getResponseCode();
        if (code == BillingClient.BillingResponseCode.OK && list != null) {
            for (Purchase p : list) emit("purchase_update", purchaseJson(p).toString());
            return;
        }
        emit("purchase_failed", pendingProduct, code, r.getDebugMessage());
        if (code == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) restorePurchases();
    }

    private JSONObject purchaseJson(Purchase p) {
        JSONObject o = new JSONObject();
        try {
            o.put("products", new JSONArray(p.getProducts()));
            o.put("token", p.getPurchaseToken());
            o.put("state", p.getPurchaseState());
            o.put("acknowledged", p.isAcknowledged());
            o.put("auto_renewing", p.isAutoRenewing());
            o.put("order_id", p.getOrderId() == null ? "" : p.getOrderId());
            o.put("purchase_time", p.getPurchaseTime());
            o.put("quantity", p.getQuantity());
            Activity a = getActivity();
            boolean pkgOk = a == null || a.getPackageName().equals(p.getPackageName());
            o.put("key_configured", !licenseKey.isEmpty());
            o.put("verified", pkgOk && verify(licenseKey, p.getOriginalJson(), p.getSignature()));
        } catch (JSONException e) {
            Log.e(TAG, "purchase json", e);
        }
        return o;
    }

    /** Play Console > Para kazanma kurulumu > Lisanslama: Base64 RSA ortak anahtar. */
    private static boolean verify(String base64Key, String data, String signature) {
        if (TextUtils.isEmpty(base64Key) || TextUtils.isEmpty(data) || TextUtils.isEmpty(signature)) return false;
        try {
            byte[] keyBytes = Base64.decode(base64Key, Base64.DEFAULT);
            PublicKey key = KeyFactory.getInstance("RSA").generatePublic(new X509EncodedKeySpec(keyBytes));
            Signature sig = Signature.getInstance("SHA1withRSA");
            sig.initVerify(key);
            sig.update(data.getBytes("UTF-8"));
            return sig.verify(Base64.decode(signature, Base64.DEFAULT));
        } catch (Exception e) {
            Log.w(TAG, "signature verification failed", e);
            return false;
        }
    }

    @UsedByGodot
    public void acknowledge(String token) {
        if (!billingIsReady()) {
            emit("acknowledge_result", token, false, "billing not ready");
            return;
        }
        billing.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build(),
                r -> emit("acknowledge_result", token,
                        r.getResponseCode() == BillingClient.BillingResponseCode.OK, r.getDebugMessage()));
    }

    @UsedByGodot
    public void consume(String token) {
        if (!billingIsReady()) {
            emit("consume_result", token, false, "billing not ready");
            return;
        }
        billing.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build(),
                (r, t) -> emit("consume_result", token,
                        r.getResponseCode() == BillingClient.BillingResponseCode.OK, r.getDebugMessage()));
    }

    /** Hem tek seferlik ürünleri hem abonelikleri sorgular; purchases_restored(JSON, ok). */
    @UsedByGodot
    public void restorePurchases() {
        if (!billingIsReady()) {
            emit("purchases_restored", "[]", false);
            return;
        }
        final JSONArray all = new JSONArray();
        final int[] left = {2};
        final boolean[] ok = {true};
        for (String t : Arrays.asList(BillingClient.ProductType.INAPP, BillingClient.ProductType.SUBS)) {
            billing.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(t).build(), (r, list) -> {
                synchronized (all) {
                    if (r.getResponseCode() == BillingClient.BillingResponseCode.OK && list != null) {
                        for (Purchase p : list) all.put(purchaseJson(p));
                    } else {
                        ok[0] = false;
                    }
                    left[0]--;
                    if (left[0] == 0) emit("purchases_restored", all.toString(), ok[0]);
                }
            });
        }
    }

    // ------------------------------------------------------------------ Consent (UMP)

    @UsedByGodot
    public void consentRequest(boolean debugEea, String testDeviceHash, boolean underAgeOfConsent) {
        final Activity a = getActivity();
        if (a == null) {
            emit("consent_finished", false, "no activity");
            return;
        }
        a.runOnUiThread(() -> {
            consent = UserMessagingPlatform.getConsentInformation(a);
            ConsentRequestParameters.Builder b = new ConsentRequestParameters.Builder()
                    .setTagForUnderAgeOfConsent(underAgeOfConsent);
            if (debugEea) {
                ConsentDebugSettings.Builder d = new ConsentDebugSettings.Builder(a)
                        .setDebugGeography(ConsentDebugSettings.DebugGeography.DEBUG_GEOGRAPHY_EEA);
                if (!TextUtils.isEmpty(testDeviceHash)) d.addTestDeviceHashedId(testDeviceHash);
                b.setConsentDebugSettings(d.build());
            }
            consent.requestConsentInfoUpdate(a, b.build(),
                    () -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(a, err ->
                            emit("consent_finished", consent.canRequestAds(), err == null ? "" : err.getMessage())),
                    err -> emit("consent_finished", consent.canRequestAds(), err == null ? "" : err.getMessage()));
        });
    }

    @UsedByGodot
    public boolean canRequestAds() {
        return consent != null && consent.canRequestAds();
    }

    @UsedByGodot
    public boolean privacyOptionsRequired() {
        return consent != null && consent.getPrivacyOptionsRequirementStatus()
                == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED;
    }

    @UsedByGodot
    public void showPrivacyOptions() {
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> UserMessagingPlatform.showPrivacyOptionsForm(a, err ->
                emit("consent_finished", canRequestAds(), err == null ? "" : err.getMessage())));
    }

    // ------------------------------------------------------------------ Rewarded ads

    @UsedByGodot
    public void adsInitialize(String[] testDeviceIds) {
        final Activity a = getActivity();
        if (a == null || adsInitStarted) {
            if (adsReady) emit("ads_ready");
            return;
        }
        if (!canRequestAds()) return;
        adsInitStarted = true;
        RequestConfiguration.Builder rc = new RequestConfiguration.Builder();
        if (testDeviceIds != null && testDeviceIds.length > 0) rc.setTestDeviceIds(Arrays.asList(testDeviceIds));
        MobileAds.setRequestConfiguration(rc.build());
        new Thread(() -> MobileAds.initialize(a, status -> {
            adsReady = true;
            emit("ads_ready");
        })).start();
    }

    @UsedByGodot
    public void loadRewarded(String unitId) {
        final Activity a = getActivity();
        if (a == null || !adsReady || !canRequestAds()) {
            emit("ad_load_failed", -1, "ads not ready");
            return;
        }
        if (rewardLoading || rewarded != null) {
            if (rewarded != null) emit("ad_loaded");
            return;
        }
        rewardLoading = true;
        a.runOnUiThread(() -> RewardedAd.load(a, unitId, new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
            @Override
            public void onAdLoaded(RewardedAd ad) {
                rewardLoading = false;
                rewarded = ad;
                emit("ad_loaded");
            }

            @Override
            public void onAdFailedToLoad(LoadAdError e) {
                rewardLoading = false;
                rewarded = null;
                emit("ad_load_failed", e.getCode(), e.getMessage());
            }
        }));
    }

    @UsedByGodot
    public boolean isRewardedReady() {
        return rewarded != null;
    }

    @UsedByGodot
    public void showRewarded() {
        final Activity a = getActivity();
        if (a == null) {
            emit("ad_show_failed", -1, "no activity");
            return;
        }
        a.runOnUiThread(() -> {
            final RewardedAd ad = rewarded;
            if (ad == null) {
                emit("ad_show_failed", -2, "ad not loaded");
                return;
            }
            rewarded = null;
            rewardEarned = false;
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() {
                    emit("ad_closed", rewardEarned);
                }

                @Override
                public void onAdFailedToShowFullScreenContent(AdError e) {
                    emit("ad_show_failed", e.getCode(), e.getMessage());
                }
            });
            ad.show(a, item -> {
                rewardEarned = true;
                emit("ad_reward_earned", item.getType(), item.getAmount());
            });
        });
    }

    @Override
    public void onMainDestroy() {
        if (billing != null) billing.endConnection();
        super.onMainDestroy();
    }
}
