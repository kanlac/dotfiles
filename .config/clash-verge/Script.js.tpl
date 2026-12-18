/**
 * Personal Clash/Mihomo profile transformer.
 *
 * This file is the single source of truth for a Clash/Mihomo client profile.
 * It can be used directly as a Clash Verge profile script. Keep it
 * public-safe: self-hosted nodes should live in remote subscriptions, not here.
 *
 * Note: external-controller / secret / ports are reserved by Clash Verge itself
 * (merge_default_config) and CANNOT be set here — configure them in Clash Verge's
 * own config.yaml. This script only controls proxies / groups / rules / dns / tun.
 */

// Rendered from an ignored, mode-0600 local inventory. Never put real proxy
// credentials in this public template.
const SERVICE_ROUTING_PRIVATE = __SERVICE_ROUTING_PRIVATE__;
const SERVICE_ROUTING_PROVIDERS = SERVICE_ROUTING_PRIVATE.providers;
const SERVICE_EGRESS_POLICIES = SERVICE_ROUTING_PRIVATE.policies;
const SERVICE_ROUTING_ROUTE_EXCLUDES = SERVICE_ROUTING_PRIVATE.routeExcludeAddresses;
const SPOTIFY_POLICY_GROUP = "SPOTIFY";
// Policies whose group may also use airport nodes. Every other service policy
// is fail-closed: REJECT-DROP plus its registry providers only.
const OPEN_EGRESS_POLICIES = new Set(["google"]);
const GOOGLE_CLIENT_GEOSITE = "google";
// Subscriptions ship traffic/expiry pseudo-nodes; keep them out of the
// open group's include-all list.
const INFO_NODE_FILTER = "用量`剩余`到期`流量`套餐`官网`重置`(?i:expire|traffic)";
const SPOTIFY_PROVIDER_IDS = Object.keys(SERVICE_ROUTING_PROVIDERS);
const SERVICE_GROUP_NAMES = new Set(
  [
    ...Object.values(SERVICE_EGRESS_POLICIES).map(policy => policy.group),
    SPOTIFY_POLICY_GROUP,
  ]
);

const FAKE_IP_FILTER = [
  "*.lan",
  "*.local",
  "*.arpa",
  "time.*.com",
  "ntp.*.com",
  "+.market.xiaomi.com",
  "localhost.ptlogin2.qq.com",
  "*.msftncsi.com",
  "www.msftconnecttest.com",
  // Captive portal / 公共 WiFi 登录探测：必须拿真实 IP，
  // 否则 fake-ip 会让门户跳转拦截失效，星巴克等登录页弹不出来。
  "captive.apple.com",
  "*.apple.com.akadns.net",
  "connectivitycheck.gstatic.com",
  "connectivitycheck.android.com",
  "*.network-auth.com",
  "detectportal.firefox.com",
  "*.kanlac.store",
  "kanlac.store",
];

const CLAUDE_PROCESS_RULES = [
  "PROCESS-NAME,Aibo",
  "PROCESS-PATH-REGEX,.*/Claude\\.app/Contents/.*",
  "PROCESS-PATH-REGEX,.*/Claude Duet\\.app/Contents/.*",

  "PROCESS-NAME,claude",
  "PROCESS-NAME,Claude",
  "PROCESS-PATH-REGEX,.*/(@anthropic-ai/claude-code|\\.local/share/claude)/.*",
];

const OPENAI_PROCESS_RULES = [
  "PROCESS-NAME,codex",
  "PROCESS-NAME,codex-code-mode-host",
  "PROCESS-NAME,ChatGPT",
  "PROCESS-PATH-REGEX,.*/(@openai/codex|\\.codex)/.*",
];

// Antigravity CLI (agy), its helper binaries under ~/.gemini/antigravity*,
// the Antigravity IDE bundle and its extension directory.
const GOOGLE_PROCESS_RULES = [
  "PROCESS-NAME,agy",
  "PROCESS-PATH-REGEX,.*/Antigravity\\.app/Contents/.*",
  "PROCESS-PATH-REGEX,.*/\\.(antigravity|gemini/antigravity[^/]*)/.*",
];

function dnsNameserversFor(policy) {
  return [
    `https://1.1.1.1/dns-query#${policy}`,
    `https://8.8.8.8/dns-query#${policy}`,
  ];
}

const AIRPORT_RULES = [
  "DOMAIN-KEYWORD,reddit",
  "DOMAIN-KEYWORD,runpod",
];

const REMOTE_RULE_PROVIDERS = {
  "kanlac-anthropic": {
    type: "http",
    behavior: "classical",
    format: "text",
    url: "https://raw.githubusercontent.com/kanlac/proxy-rules/main/rules/ai/anthropic.list",
    path: "./ruleset/kanlac-anthropic.list",
    interval: 86400,
  },
  "kanlac-openai": {
    type: "http",
    behavior: "classical",
    format: "text",
    url: "https://raw.githubusercontent.com/kanlac/proxy-rules/main/rules/ai/openai.list",
    path: "./ruleset/kanlac-openai.list",
    interval: 86400,
  },
  "kanlac-google": {
    type: "http",
    behavior: "classical",
    format: "text",
    url: "https://raw.githubusercontent.com/kanlac/proxy-rules/main/rules/ai/google.list",
    path: "./ruleset/kanlac-google.list",
    interval: 86400,
  },
  "kanlac-spotify": {
    type: "http",
    behavior: "classical",
    format: "yaml",
    url: "https://cdn.jsdelivr.net/gh/blackmatrix7/ios_rule_script@master/rule/Clash/Spotify/Spotify_No_Resolve.yaml",
    path: "./ruleset/spotify.yaml",
    interval: 86400,
  },
};

// 公共 WiFi 强制门户（captive portal）探测流量一律直连，
// 不要走代理（登录前代理不可达），让系统能弹出登录页。
const CAPTIVE_PORTAL_RULES = [
  "DOMAIN,captive.apple.com,DIRECT",
  "DOMAIN-SUFFIX,captive.apple.com,DIRECT",
  "DOMAIN,connectivitycheck.gstatic.com,DIRECT",
  "DOMAIN-SUFFIX,connectivitycheck.gstatic.com,DIRECT",
  "DOMAIN-SUFFIX,connectivitycheck.android.com,DIRECT",
  "DOMAIN-SUFFIX,network-auth.com,DIRECT",
  "DOMAIN-SUFFIX,detectportal.firefox.com,DIRECT",
  "PROCESS-NAME,Captive Network Assistant,DIRECT",
  "PROCESS-NAME,CaptiveNetworkAssistant,DIRECT",
  "PROCESS-NAME,captiveagent,DIRECT",
];

const AIRPORT_CONTROL_RULES = [
  "DOMAIN-SUFFIX,kanlac.store,DIRECT",
];

function findAirportGroup(config) {
  const groups = config["proxy-groups"] || [];
  const proxyGroup = groups.find(group => group.name === "PROXY" && group.type === "select");
  if (proxyGroup) return proxyGroup.name;

  const selectGroup = groups.find(group =>
    group.type === "select" && !SERVICE_GROUP_NAMES.has(group.name)
  );
  return selectGroup && selectGroup.name;
}

function removeByName(items, name) {
  return (items || []).filter(item => item.name !== name);
}

function applyServiceEgress(config, airport) {
  config["proxy-providers"] = {
    ...(config["proxy-providers"] || {}),
    ...SERVICE_ROUTING_PROVIDERS,
  };

  for (const [service, policy] of Object.entries(SERVICE_EGRESS_POLICIES).reverse()) {
    config["proxy-groups"] = removeByName(config["proxy-groups"], policy.group);
    // Open groups default to the airport group, so adding one never changes
    // where traffic already goes until a node is picked explicitly.
    config["proxy-groups"].unshift(OPEN_EGRESS_POLICIES.has(service)
      ? {
          name: policy.group,
          type: "select",
          proxies: airport ? [airport] : [],
          "include-all-proxies": true,
          "exclude-filter": INFO_NODE_FILTER,
          use: policy.use,
        }
      : {
          name: policy.group,
          type: "select",
          proxies: ["REJECT-DROP"],
          use: policy.use,
        });
  }

  config["proxy-groups"] = removeByName(config["proxy-groups"], SPOTIFY_POLICY_GROUP);
  config["proxy-groups"].unshift({
    name: SPOTIFY_POLICY_GROUP,
    type: "select",
    proxies: ["DIRECT"],
    use: SPOTIFY_PROVIDER_IDS,
  });
}

function appendPolicy(rule, policy) {
  const noResolve = ",no-resolve";
  if (rule.endsWith(noResolve)) {
    return `${rule.slice(0, -noResolve.length)},${policy}${noResolve}`;
  }
  return `${rule},${policy}`;
}

function isIpLiteral(server) {
  return /^(?:\d{1,3}\.){3}\d{1,3}$/.test(server);
}

function routeExcludeAddresses(config) {
  const addresses = new Set([
    ...(config.tun?.["route-exclude-address"] || []),
    ...SERVICE_ROUTING_ROUTE_EXCLUDES,
  ]);

  for (const proxy of config.proxies || []) {
    if (isIpLiteral(proxy.server)) {
      addresses.add(`${proxy.server}/32`);
    }
  }

  return [...addresses].sort();
}

function applyDns(config, airport) {
  const defaultNameservers = airport
    ? dnsNameserversFor(airport)
    : ["https://1.1.1.1/dns-query", "https://8.8.8.8/dns-query"];
  const anthropicGroup = SERVICE_EGRESS_POLICIES.anthropic.group;
  const openaiGroup = SERVICE_EGRESS_POLICIES.openai.group;
  const googleGroup = SERVICE_EGRESS_POLICIES.google.group;
  config.dns = {
    enable: true,
    ipv6: false,
    listen: ":53",
    "enhanced-mode": "fake-ip",
    "fake-ip-range": "198.18.0.1/16",
    "fake-ip-filter-mode": "blacklist",
    "prefer-h3": false,
    "respect-rules": true,
    "use-hosts": false,
    "use-system-hosts": false,
    "fake-ip-filter": FAKE_IP_FILTER,
    "default-nameserver": [
      "1.1.1.1",
      "8.8.8.8",
    ],
    nameserver: defaultNameservers,
    fallback: [],
    "nameserver-policy": {
      ...(config.dns?.["nameserver-policy"] || {}),
      "rule-set:kanlac-anthropic": dnsNameserversFor(anthropicGroup),
      "rule-set:kanlac-openai": dnsNameserversFor(openaiGroup),
      "rule-set:kanlac-google": dnsNameserversFor(googleGroup),
      [`geosite:${GOOGLE_CLIENT_GEOSITE}`]: dnsNameserversFor(googleGroup),
      "geosite:cn": [
        "https://223.5.5.5/dns-query",
        "https://1.12.12.12/dns-query",
      ],
      "*.lan": "system",
      "*.local": "system",
      "*.ts.net": "100.100.100.100",
    },
    // Keep bootstrap DNS literal to avoid a proxy-domain resolution loop.
    "proxy-server-nameserver": [
      "1.1.1.1",
      "8.8.8.8",
    ],
    "direct-nameserver": [
      "https://223.5.5.5/dns-query",
      "https://1.12.12.12/dns-query",
    ],
    "direct-nameserver-follow-policy": true,
    "fallback-filter": {
      geoip: true,
      "geoip-code": "CN",
      ipcidr: [
        "240.0.0.0/4",
        "0.0.0.0/32",
      ],
      domain: [
        "+.google.com",
        "+.facebook.com",
        "+.youtube.com",
      ],
    },
  };
}

function applyTun(config) {
  config.tun = {
    ...(config.tun || {}),
    enable: true,
    stack: "gvisor",
    device: "utun1024",
    "auto-route": true,
    "auto-detect-interface": true,
    "dns-hijack": ["any:53"],
    "route-exclude-address": routeExcludeAddresses(config),
    mtu: 1500,
    "strict-route": false,
  };
}

function applySniffer(config) {
  config.sniffer = {
    enable: true,
    sniff: {
      TLS: {
        ports: [443, 8443, 2096],
        "override-destination": true,
      },
      HTTP: {
        ports: [80, "8080-8880"],
        "override-destination": true,
      },
    },
    "skip-domain": [
      "Mijia Cloud",
      "dlg.io.mi.com",
    ],
  };
}

function applyRuleProviders(config, airport) {
  const downloadProxy = airport || "DIRECT";
  const existingProviders = config["rule-providers"] || {};
  config["rule-providers"] = {
    ...existingProviders,
    ...Object.fromEntries(
      Object.entries(REMOTE_RULE_PROVIDERS).map(([name, provider]) => {
        // Global Merge supplies the offline AI rule payload before this script runs.
        const payload = existingProviders[name]?.payload;
        const definition = {...provider, proxy: downloadProxy};
        if (name !== "kanlac-spotify" && Array.isArray(payload)) {
          definition.payload = payload;
        }
        return [name, definition];
      })
    ),
  };
}

function applyRules(config, airport) {
  const subscriptionRules = (config.rules || []).map(rule =>
    airport && rule === "MATCH,DIRECT" ? `MATCH,${airport}` : rule
  );

  const claudeRules = [...CLAUDE_PROCESS_RULES, "RULE-SET,kanlac-anthropic"];
  const googleGroup = SERVICE_EGRESS_POLICIES.google.group;
  const googleRules = [
    ...GOOGLE_PROCESS_RULES,
    "RULE-SET,kanlac-google",
    `GEOSITE,${GOOGLE_CLIENT_GEOSITE}`,
  ];
  const prependRule = [
    "IP-CIDR,127.0.0.0/8,DIRECT,no-resolve",
    "IP-CIDR6,::1/128,DIRECT,no-resolve",
    "IP-CIDR,100.64.0.0/10,DIRECT,no-resolve",
    "IP-CIDR,100.100.100.100/32,DIRECT,no-resolve",
    "DOMAIN,localhost,DIRECT",
    "DOMAIN-SUFFIX,local,DIRECT",
    "DOMAIN-SUFFIX,ts.net,DIRECT",

    // Deny UDP before geographic fallbacks, even if the selected node supports UDP.
    ...claudeRules.map(rule => `AND,((NETWORK,UDP),(${rule})),REJECT-DROP`),
    ...claudeRules.map(rule => appendPolicy(rule, SERVICE_EGRESS_POLICIES.anthropic.group)),
    ...claudeRules.map(rule => appendPolicy(rule, "REJECT-DROP")),

    "PROCESS-NAME,Spotify,SPOTIFY",
    "RULE-SET,kanlac-spotify,SPOTIFY",
    ...OPENAI_PROCESS_RULES.map(rule =>
      appendPolicy(rule, SERVICE_EGRESS_POLICIES.openai.group)
    ),
    `RULE-SET,kanlac-openai,${SERVICE_EGRESS_POLICIES.openai.group}`,

    "DOMAIN-KEYWORD,immersivetranslate,DIRECT",
    "DOMAIN-KEYWORD,feishu,DIRECT",

    ...CAPTIVE_PORTAL_RULES,
    ...AIRPORT_CONTROL_RULES,

    "PROCESS-NAME,WeChat,DIRECT",

    // After captive-portal probes (connectivitycheck.gstatic.com stays
    // DIRECT) and before airport-specific rules (git over googlesource).
    ...googleRules.map(rule => appendPolicy(rule, googleGroup)),
    // Mihomo skips a rule whose node lacks UDP. Reject instead of letting
    // Google QUIC fall through to later rules; clients retry over TCP.
    ...googleRules.map(rule => `AND,((NETWORK,UDP),(${rule})),REJECT`),

    ...(airport ? [
      `PROCESS-NAME,git-remote-http,${airport}`,
      ...AIRPORT_RULES.map(rule => appendPolicy(rule, airport)),
    ] : []),
  ];

  // Keep subscription rules ahead of generic CN/GEOIP fallbacks so
  // subscription-owned routing (e.g. Apple CDN direct vs overseas Apple proxy)
  // is not shadowed by the global overlay.
  const existingRules = new Set(subscriptionRules);
  const fallbackCnRules = [
    "GEOSITE,CN,DIRECT",
    "GEOIP,PRIVATE,DIRECT",
    "GEOIP,CN,DIRECT",
  ].filter(rule => !existingRules.has(rule));
  const tailAnchor = subscriptionRules.findIndex(rule =>
    rule === "GEOIP,CN,DIRECT" || rule.startsWith("MATCH,")
  );
  const mergedSubscriptionRules = tailAnchor === -1
    ? [...subscriptionRules, ...fallbackCnRules]
    : [
        ...subscriptionRules.slice(0, tailAnchor),
        ...fallbackCnRules,
        ...subscriptionRules.slice(tailAnchor),
      ];

  config.rules = prependRule.concat(mergedSubscriptionRules);
}

function main(config) {
  // A historical profile may still bind this transformer in addition to the
  // global Script. Treat the injected group + providers as an idempotency marker.
  const existingGroups = new Map(
    (config["proxy-groups"] || []).map(group => [group.name, group])
  );
  const existingProviders = config["proxy-providers"] || {};
  // Compare the member list exactly. A containment check would treat a stale
  // wider group (say yfho+legal) as already satisfying a narrower target
  // (legal only) and return early, silently keeping a retired provider after
  // it is dropped from the inventory.
  const usesExactly = (group, wanted) =>
    Array.isArray(group?.use) &&
    group.use.length === wanted.length &&
    wanted.every((provider, index) =>
      group.use[index] === provider && existingProviders[provider]
    );
  if (
    Object.values(SERVICE_EGRESS_POLICIES).every(policy =>
      usesExactly(existingGroups.get(policy.group), policy.use)
    ) &&
    existingGroups.get(SPOTIFY_POLICY_GROUP)?.proxies?.includes("DIRECT") &&
    usesExactly(existingGroups.get(SPOTIFY_POLICY_GROUP), SPOTIFY_PROVIDER_IDS)
  ) {
    return config;
  }

  const airport = findAirportGroup(config);
  applyDns(config, airport);
  applyTun(config);
  applySniffer(config);
  applyServiceEgress(config, airport);
  applyRuleProviders(config, airport);
  applyRules(config, airport);
  return config;
}
