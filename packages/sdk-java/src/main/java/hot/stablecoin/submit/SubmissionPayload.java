package hot.stablecoin.submit;

import java.util.List;

public final class SubmissionPayload {
    private final String name;
    private final String tagline;
    private final String website;
    private final List<String> categories;
    private final String contactEmail;
    private final List<String> chains;
    private final List<String> stablecoins;
    private final String country;
    private final List<String> geoFocus;
    private final String twitter;
    private final String github;
    private final String docs;
    private final String tierRequested;
    private final String billingPeriod;
    private final String paymentProvider;
    private final String featuredScopeSlug;

    private SubmissionPayload(Builder b) {
        this.name = b.name;
        this.tagline = b.tagline;
        this.website = b.website;
        this.categories = List.copyOf(b.categories);
        this.contactEmail = b.contactEmail;
        this.chains = b.chains == null ? null : List.copyOf(b.chains);
        this.stablecoins = b.stablecoins == null ? null : List.copyOf(b.stablecoins);
        this.country = b.country;
        this.geoFocus = b.geoFocus == null ? null : List.copyOf(b.geoFocus);
        this.twitter = b.twitter;
        this.github = b.github;
        this.docs = b.docs;
        this.tierRequested = b.tierRequested;
        this.billingPeriod = b.billingPeriod;
        this.paymentProvider = b.paymentProvider;
        this.featuredScopeSlug = b.featuredScopeSlug;
    }

    public static Builder builder() {
        return new Builder();
    }

    String toJson() {
        StringBuilder sb = new StringBuilder("{");
        field(sb, "name", name, true);
        field(sb, "tagline", tagline, false);
        field(sb, "website", website, false);
        array(sb, "categories", categories);
        array(sb, "chains", chains);
        array(sb, "stablecoins", stablecoins);
        field(sb, "country", country, false);
        array(sb, "geo_focus", geoFocus);
        field(sb, "twitter", twitter, false);
        field(sb, "github", github, false);
        field(sb, "docs", docs, false);
        field(sb, "contact_email", contactEmail, false);
        field(sb, "tier_requested", tierRequested, false);
        field(sb, "billing_period", billingPeriod, false);
        field(sb, "payment_provider", paymentProvider, false);
        field(sb, "featured_scope_slug", featuredScopeSlug, false);
        sb.append('}');
        return sb.toString();
    }

    private static void field(StringBuilder sb, String key, String value, boolean first) {
        if (value == null) return;
        if (!first && sb.charAt(sb.length() - 1) != '{') sb.append(',');
        MiniJson.writeString(sb, key);
        sb.append(':');
        MiniJson.writeString(sb, value);
    }

    private static void array(StringBuilder sb, String key, List<String> values) {
        if (values == null) return;
        if (sb.charAt(sb.length() - 1) != '{') sb.append(',');
        MiniJson.writeString(sb, key);
        sb.append(":[");
        for (int i = 0; i < values.size(); i++) {
            if (i > 0) sb.append(',');
            MiniJson.writeString(sb, values.get(i));
        }
        sb.append(']');
    }

    public static final class Builder {
        private String name;
        private String tagline;
        private String website;
        private List<String> categories;
        private String contactEmail;
        private List<String> chains;
        private List<String> stablecoins;
        private String country;
        private List<String> geoFocus;
        private String twitter;
        private String github;
        private String docs;
        private String tierRequested;
        private String billingPeriod;
        private String paymentProvider;
        private String featuredScopeSlug;

        public Builder name(String v) { this.name = v; return this; }
        public Builder tagline(String v) { this.tagline = v; return this; }
        public Builder website(String v) { this.website = v; return this; }
        public Builder categories(List<String> v) { this.categories = v; return this; }
        public Builder contactEmail(String v) { this.contactEmail = v; return this; }
        public Builder chains(List<String> v) { this.chains = v; return this; }
        public Builder stablecoins(List<String> v) { this.stablecoins = v; return this; }
        public Builder country(String v) { this.country = v; return this; }
        public Builder geoFocus(List<String> v) { this.geoFocus = v; return this; }
        public Builder twitter(String v) { this.twitter = v; return this; }
        public Builder github(String v) { this.github = v; return this; }
        public Builder docs(String v) { this.docs = v; return this; }
        public Builder tierRequested(String v) { this.tierRequested = v; return this; }
        public Builder billingPeriod(String v) { this.billingPeriod = v; return this; }
        public Builder paymentProvider(String v) { this.paymentProvider = v; return this; }
        public Builder featuredScopeSlug(String v) { this.featuredScopeSlug = v; return this; }

        public SubmissionPayload build() {
            if (name == null || tagline == null || website == null || categories == null || categories.isEmpty()
                    || contactEmail == null) {
                throw new IllegalArgumentException("name, tagline, website, categories and contactEmail are required");
            }
            return new SubmissionPayload(this);
        }
    }
}
