/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at http://mozilla.org/MPL/2.0/. */

"use strict";

const kDisabledHost = "speculative-disabled.example.com";
const kEnabledHost = "speculative-enabled.example.com";

let trrServer;

async function registerHostAnswers(host) {
  await trrServer.registerDoHAnswers(host, "HTTPS", {
    answers: [
      {
        name: host,
        ttl: 55,
        type: "HTTPS",
        flush: false,
        data: {
          priority: 1,
          name: host,
          values: [
            { key: "alpn", value: ["h2"] },
            { key: "echconfig", value: "456..." },
          ],
        },
      },
    ],
  });
  await trrServer.registerDoHAnswers(host, "A", {
    answers: [
      {
        name: host,
        ttl: 55,
        type: "A",
        flush: false,
        data: "127.0.0.1",
      },
    ],
  });
}

function speculativeConnect(host) {
  const uri = Services.io.newURI(`https://${host}/`);
  // Use the same entry point as SessionStore.#prepareConnectionToHost().
  Services.io.speculativeConnectWithOriginAttributes(uri, {}, null, false);
}

async function waitForTrrRequest(host, type) {
  for (let attempt = 0; attempt < 100; attempt++) {
    if ((await trrServer.requestCount(host, type)) > 0) {
      return;
    }
    await new Promise(resolve => do_timeout(50, resolve));
  }
  Assert.ok(false, `Timed out waiting for ${type} query for ${host}`);
}

add_task(async function setup() {
  trr_test_setup();

  trrServer = new TRRServer();
  await trrServer.start();

  Services.prefs.setIntPref("network.trr.mode", 3);
  Services.prefs.setCharPref(
    "network.trr.uri",
    `https://foo.example.com:${trrServer.port()}/dns-query`
  );
  Services.prefs.setBoolPref("network.dns.echconfig.enabled", true);
  Services.prefs.setBoolPref(
    "network.dns.https_rr.check_record_with_cname",
    true
  );
  Services.prefs.setBoolPref("network.http.http3.enable", true);
  Services.prefs.setBoolPref("network.http.happy_eyeballs_enabled", false);

  await registerHostAnswers(kDisabledHost);
  await registerHostAnswers(kEnabledHost);

  registerCleanupFunction(async () => {
    Services.obs.notifyObservers(null, "net:cancel-all-connections");
    trr_clear_prefs();
    Services.prefs.clearUserPref("network.dns.echconfig.enabled");
    Services.prefs.clearUserPref(
      "network.dns.https_rr.check_record_with_cname"
    );
    Services.prefs.clearUserPref("network.http.http3.enable");
    Services.prefs.clearUserPref("network.http.happy_eyeballs_enabled");
    Services.prefs.clearUserPref("network.http.speculative-parallel-limit");
    Services.dns.clearCache(true);
    if (trrServer) {
      await trrServer.stop();
      trrServer = null;
    }
  });
});

add_task(async function testZeroSpeculativeLimitSkipsHTTPSRRLookup() {
  Services.dns.clearCache(true);
  Services.prefs.setIntPref("network.http.speculative-parallel-limit", 0);

  speculativeConnect(kDisabledHost);

  // Let the socket-thread event and any resulting DNS request complete.
  await new Promise(resolve => do_timeout(1000, resolve));

  Assert.equal(
    await trrServer.requestCount(kDisabledHost, "HTTPS"),
    0,
    "A zero speculative connection limit must suppress the HTTPS RR lookup"
  );
  Assert.equal(
    await trrServer.requestCount(kDisabledHost, "A"),
    0,
    "A zero speculative connection limit must suppress address lookup too"
  );
});

add_task(async function testPositiveSpeculativeLimitStillFetchesHTTPSRR() {
  Services.dns.clearCache(true);
  Services.prefs.setIntPref("network.http.speculative-parallel-limit", 1);

  speculativeConnect(kEnabledHost);
  await waitForTrrRequest(kEnabledHost, "HTTPS");
  await waitForTrrRequest(kEnabledHost, "A");

  Assert.greater(
    await trrServer.requestCount(kEnabledHost, "HTTPS"),
    0,
    "HTTPS RR lookup must remain enabled when speculative connections " +
      "are allowed"
  );
  Assert.greater(
    await trrServer.requestCount(kEnabledHost, "A"),
    0,
    "Address lookup must remain enabled when speculative connections " +
      "are allowed"
  );
});
