/* Any copyright is dedicated to the Public Domain.
   http://creativecommons.org/publicdomain/zero/1.0/ */

"use strict";


const UPLOAD_PREF = "datareporting.healthreport.uploadEnabled";
const LOCALHOST_PREF = "telemetry.fog.test.localhost_port";

// FOG needs a profile directory to put its data in.
do_get_profile();

// We want Glean to use a localhost server so we can be SURE not to send data to the outside world.
// Yes, the port spells GLEAN on a T9 keyboard, why do you ask?
Services.prefs.setIntPref(LOCALHOST_PREF, 45326);
// We need to initialize it once, otherwise operations will be stuck in the pre-init queue.
Services.fog.initializeFOG();

add_task(function test_fog_does_not_store_backup_client_id() {


  Assert.equal(
    "",
    Services.prefs.getStringPref("telemetry.fog.backup.client_id"),
    "FOG must not persist a client ID in preferences."
  );
});

add_task(function test_fog_collection_cannot_be_enabled_by_prefs() {
  // Attempt to re-enable collection after FOG has initialized.
  Services.prefs.setIntPref(LOCALHOST_PREF, -1);
  Services.prefs.setBoolPref(UPLOAD_PREF, true);

  const value = 42;
  Glean.testOnly.meaningOfLife.set(value);

  Assert.equal(
    undefined,
    Glean.testOnly.meaningOfLife.testGetValue("test-ping"),
    "Glean must not record metrics when recording and upload prefs are enabled."
  );

  // Disabling the preferences again must not change the result.
  Services.prefs.setBoolPref(UPLOAD_PREF, false);
  Services.prefs.setIntPref(LOCALHOST_PREF, 0);

  Assert.equal(
    undefined,
    Glean.testOnly.meaningOfLife.testGetValue("test-ping"),
    "Glean collection must remain disabled after preference changes."
  );
});
