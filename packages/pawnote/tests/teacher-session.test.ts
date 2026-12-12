import assert from "node:assert/strict";
import test from "node:test";
import forge from "node-forge";
import {
  AccountKind,
  createSessionHandle,
  decodeTeacherJournal,
  finishDeviceLogin,
  journalSlot,
  loginCredentials,
  loginQrCode,
  loginToken,
  SecurityError,
  teacherTimetableFromWeek
} from "@cafe-latte/pawnote";
import { AES } from "../src/api/private/aes.ts";

const portal = "https://school.example.invalid/pronote";
const account = { username: "Prof", kind: AccountKind.TEACHER, url: portal, deviceUUID: "fixture" };
const day = { V: "07/12/2026" };
const start = { V: "07/12/2026 09:00:00" };
const whole = { N: "class", G: 1, L: "6 A" };
const course = { N: "course", G: 3, DateDuCours: start, place: 0, duree: 1, ListeContenus: { V: [whole] } };
const prompt = {
  actionsDoubleAuth: { V: "[3]" },
  modesPossibles: { V: "[1]" },
  reglesSaisieMDP: { min: 8, max: 32, regles: { V: "[]" } }
};

// Keep the real request queue and decoders. Only the portal is simulated.
function teacherPortal(options: { prompt?: boolean, rejectPin?: boolean, failProfile?: boolean } = {}) {
  const calls: string[] = [];
  const session = createSessionHandle(async (request) => {
    const reply = (content: string) => ({ status: 200, headers: new Headers(), content });
    const data = (value: object) => reply(JSON.stringify({ dataSec: { data: value } }));
    if (request.url.pathname.endsWith("/mobile.professeur.html")) {
      calls.push("session");
      return reply("<title>PRONOTE 2026.2.9</title><script>Start({h:123,a:8})</script>");
    }
    const { id, dataSec } = JSON.parse(String(request.content));
    calls.push(id);
    switch (id) {
      case "FonctionParametres":
        return data({
          identifiantNav: "browser",
          General: {
            versionPN: "2026.2.9", JourOuvre: day, PremierLundi: day, PremiereDate: day, DerniereDate: day,
            ListeHeuresFin: { V: [{ L: "10h00" }] }, ListeHeuresFinPourVS: { V: [{ L: "10h15" }] },
            ListePeriodes: [], listeJoursFeries: { V: [] }, PlacesParJour: 1,
            DomainesFrequences: { 1: { V: "[]" }, 2: { V: "[]" } }, LibellesFrequences: {}
          }
        });
      case "Identification":
        return data({ challenge: "fixture", modeCompLog: 1, modeCompMdp: 1 });
      case "Authentification":
        return data({ cle: "", ...(options.prompt ? prompt : { jetonConnexionAppliMobile: "rotated" }) });
      case "SecurisationCompteDoubleAuth":
        return data({ result: !options.rejectPin, dejaConnu: false, jetonConnexionAppliMobile: "confirmed" });
      case "ParametresUtilisateur":
        if (options.failProfile) {
          throw new Error("profil indisponible");
        }
        return data({
          ressource: { N: "teacher", G: 3, L: "Professeur", Etablissement: { V: { L: "Collège" } } },
          autorisations: {}, listeOnglets: []
        });
      case "PageEmploiDuTemps":
        assert.equal(dataSec.data.numeroSemaine, 1);
        assert.equal(dataSec.data.NumeroSemaine, 1);
        assert.equal(dataSec.data.ressource.N, "teacher");
        assert.deepEqual(dataSec.data.ressource, dataSec.data.Ressource);
        return data({ ListeCours: [
          course,
          { ...course, N: "group", ListeContenus: { V: [whole, { G: 2, L: "Groupe 1" }] }, utilisableCDT: false },
          { ...course, N: "cancelled", estAnnule: true },
          { ...course, N: "filled", AvecCdT: true }
        ] });
      default:
        assert.fail("Unexpected request " + id);
    }
  });
  session.onRefresh = async (refresh) => {
    assert.equal(refresh.username, "prof");
    await Promise.resolve();
    calls.push("save-" + refresh.token);
  };
  return { session, calls };
}

for (const method of ["password", "qr"]) {
  test("le premier jeton peut arriver après le PIN (" + method + ")", async () => {
    const { session, calls } = teacherPortal({ prompt: true });
    const pin = "1234";
    const encode = (text: string) => AES.encrypt(text, forge.util.createBuffer(pin), forge.util.createBuffer());
    const qr = { url: portal + "/professeur.html", login: encode(account.username), jeton: encode("fixture") };
    const login = method === "password"
      ? loginCredentials(session, { ...account, password: "Fixture" })
      : loginQrCode(session, { deviceUUID: account.deviceUUID, qr, pin });
    const error = await login.catch((e) => e);
    assert.ok(error instanceof SecurityError && error.handle.shouldEnterPIN);
    assert.deepEqual(calls, ["session", "FonctionParametres", "Identification", "Authentification"]);
    const refresh = await finishDeviceLogin(session, error.handle, "Test", pin);
    assert.equal(refresh?.token, "confirmed");
    assert.deepEqual(calls.slice(-2), ["save-confirmed", "ParametresUtilisateur"]);
    assert.equal(session.userResource.id, "teacher");
  });
}

test("un PIN refusé ne valide pas l’appareil", async () => {
  const { session, calls } = teacherPortal({ prompt: true, rejectPin: true });
  const error = await loginCredentials(session, { ...account, password: "Fixture" }).catch((e) => e);
  assert.ok(error instanceof SecurityError);
  assert.equal(await finishDeviceLogin(session, error.handle, "Test", "1234"), null);
  assert.deepEqual(calls.slice(4), ["SecurisationCompteDoubleAuth"]);
});

test("le jeton renouvelé est enregistré même si la lecture du profil échoue", async () => {
  const { session, calls } = teacherPortal({ failProfile: true });
  await assert.rejects(loginToken(session, { ...account, token: "initial" }), /profil indisponible/);
  assert.deepEqual(calls.slice(-2), ["save-rotated", "ParametresUtilisateur"]);
});

test("la première saisie tient compte de la récréation sans déplacer la fin du cours", async () => {
  const { session, calls } = teacherPortal();
  await loginCredentials(session, { ...account, password: "Fixture" });
  const table = await teacherTimetableFromWeek(session, 1);
  assert.deepEqual([...table.blankSlots], [course.N]);
  assert.deepEqual(table.planningClasses.get(course.N), whole);
  assert.equal(table.planningClasses.has("group"), false);
  const [lesson, group] = table.classes;
  assert.ok(lesson?.is === "lesson" && group?.is === "lesson");
  assert.deepEqual(lesson.groupNames, ["6 A"]);
  assert.deepEqual(group.groupNames, ["Groupe 1"]);
  const slot = journalSlot(lesson, session.instance);
  assert.equal(slot.endDate.getMinutes(), 0);
  assert.equal(slot.attendanceEndDate?.getMinutes(), 15);
  const page = {
    DateCoursDeb: start, DateCoursFin: { V: "07/12/2026 10:15:00" },
    listeClasses: { V: [whole] }, listeCahiersDeTexte: { V: [] }
  };
  assert.equal(decodeTeacherJournal(page, lesson.id, false, slot)?.initial, true);
  assert.equal(decodeTeacherJournal(page, lesson.id, false, lesson), undefined);
  assert.equal(await teacherTimetableFromWeek(session, 1, true), table);
  await teacherTimetableFromWeek(session, 1);
  assert.equal(calls.filter((id) => id === "PageEmploiDuTemps").length, 2);
});
