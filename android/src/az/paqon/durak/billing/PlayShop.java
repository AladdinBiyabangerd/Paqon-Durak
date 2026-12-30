package az.paqon.durak.billing;

import android.app.Activity;
import com.android.billingclient.api.*;
import java.util.*;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

public final class PlayShop extends GodotPlugin implements PurchasesUpdatedListener {
    private static final String VIP = "paqon_vip";
    private static final Map<String,String> PERIODS = new HashMap<>();
    static {
        PERIODS.put("weekly", "P1W");
        PERIODS.put("monthly", "P1M");
        PERIODS.put("quarterly", "P3M");
        PERIODS.put("yearly", "P1Y");
    }
    private final Map<String,BillingFlowParams.ProductDetailsParams> offers = new HashMap<>();
    private BillingClient client;
    private boolean connecting;

    public PlayShop(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "PaqonShop"; }
    @Override public Set<SignalInfo> getPluginSignals() {
        return new HashSet<>(Arrays.asList(
            new SignalInfo("shop_price",String.class,String.class),
            new SignalInfo("shop_purchase",String.class,String.class),
            new SignalInfo("shop_state",String.class)));
    }

    private void onActivity(Runnable work) {
        Activity activity = getActivity();
        if (activity != null) activity.runOnUiThread(work);
    }

    @UsedByGodot public void refresh() {
        onActivity(() -> {
            Activity activity = getActivity();
            if (activity == null || connecting) return;
            if (client == null) {
                client = BillingClient.newBuilder(activity).setListener(this)
                    .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                    .enableAutoServiceReconnection().build();
            }
            if (client.isReady()) { load(); return; }
            connecting = true;
            client.startConnection(new BillingClientStateListener() {
                public void onBillingSetupFinished(BillingResult result) {
                    connecting = false;
                    if (ok(result)) load();
                }
                public void onBillingServiceDisconnected() {
                    connecting = false;
                    emitSignal("shop_state","unavailable");
                }
            });
        });
    }

    private boolean ok(BillingResult result) {
        int code = result.getResponseCode();
        if (code == BillingClient.BillingResponseCode.OK) return true;
        emitSignal("shop_state",code == BillingClient.BillingResponseCode.USER_CANCELED ? "cancel" : "unavailable");
        return false;
    }

    private void load() {
        offers.clear();
        query(BillingClient.ProductType.SUBS, Collections.singletonList(VIP));
        query(BillingClient.ProductType.INAPP, Arrays.asList("chips_5000","chips_25000","chips_100000",
                "diamonds_55","diamonds_165","diamonds_560","diamonds_1900","diamonds_6800",
                "scene_venesiya","back_venesiya","sticker_mafia","sticker_army","sticker_royal"));
    }

    private void query(String type, List<String> ids) {
        List<QueryProductDetailsParams.Product> list = new ArrayList<>();
        for (String id:ids) list.add(QueryProductDetailsParams.Product.newBuilder()
                .setProductId(id).setProductType(type).build());
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(list).build(),
            (result, data) -> {
                if (ok(result)) for (ProductDetails p:data.getProductDetailsList()) read(p);
            });
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(type).build(),
            this::onPurchasesUpdated);
    }

    private void read(ProductDetails p) {
        if (VIP.equals(p.getProductId())) {
            if (p.getSubscriptionOfferDetails() == null) return;
            for (ProductDetails.SubscriptionOfferDetails offer:p.getSubscriptionOfferDetails()) {
                String key = offer.getBasePlanId();
                if (offer.getOfferId() != null || !PERIODS.containsKey(key)) continue;
                List<ProductDetails.PricingPhase> phases = offer.getPricingPhases().getPricingPhaseList();
                if (phases.size()!=1) continue;
                ProductDetails.PricingPhase phase = phases.get(0);
                if (phase.getRecurrenceMode()==ProductDetails.RecurrenceMode.INFINITE_RECURRING
                        && PERIODS.get(key).equals(phase.getBillingPeriod()))
                    add(key,p,offer.getOfferToken(),phase.getFormattedPrice());
            }
        } else {
            ProductDetails.OneTimePurchaseOfferDetails offer = p.getOneTimePurchaseOfferDetails();
            if (offer!=null) add(p.getProductId(),p,offer.getOfferToken(),offer.getFormattedPrice());
        }
    }

    private void add(String key, ProductDetails p, String token, String price) {
        BillingFlowParams.ProductDetailsParams.Builder builder =
                BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(p);
        if (token!=null && !token.isEmpty()) builder.setOfferToken(token);
        onActivity(() -> {
            offers.put(key,builder.build());
            emitSignal("shop_price",key,price);
        });
    }

    @UsedByGodot public void purchase(String key,String account) {
        onActivity(() -> {
            Activity activity = getActivity();
            if (activity==null || client==null || !client.isReady() || !offers.containsKey(key) || account.isEmpty()) {
                emitSignal("shop_state","unavailable");
                return;
            }
            ok(client.launchBillingFlow(activity,BillingFlowParams.newBuilder()
                .setObfuscatedAccountId(account)
                .setProductDetailsParamsList(Collections.singletonList(offers.get(key))).build()));
        });
    }

    @Override public void onPurchasesUpdated(BillingResult result,List<Purchase> orders) {
        if (!ok(result) || orders==null) return;
        for (Purchase order:orders) {
            if (order.getPurchaseState()==Purchase.PurchaseState.PURCHASED && order.getProducts().size()==1)
                emitSignal("shop_purchase",order.getProducts().get(0),order.getPurchaseToken());
            else emitSignal("shop_state","pending");
        }
    }

    @Override public void onMainDestroy() {
        if (client!=null) client.endConnection();
        client=null;
    }
}
