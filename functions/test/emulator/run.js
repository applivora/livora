/**
 * Starts the Firestore and Realtime Database emulators once and runs the tests
 * beside this file against them: npm run test:emulator [name ...]
 */
const { spawn } = require("child_process");
const fs = require("fs");
const os = require("os");
const path = require("path");

const PORT = Number(process.env.EMULATOR_PORT || 18080);
const JARS = path.join(os.homedir(), ".cache/firebase/emulators");

/** Newer emulators need Java 21, which Android Studio includes. */
function java() {
  const candidates = [
    process.env.EMULATOR_JAVA,
    "C:/Program Files/Android/Android Studio/jbr/bin/java.exe",
    "/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/java",
  ];
  return candidates.find((file) => file && fs.existsSync(file)) || "java";
}

function jar(prefix) {
  const found = fs.existsSync(JARS) ?
    fs.readdirSync(JARS).filter((f) => f.startsWith(prefix) && f.endsWith(".jar")) : [];
  if (!found.length) {
    throw new Error(`${prefix} is missing. Run: firebase setup:emulators:firestore ` +
      "and firebase setup:emulators:database");
  }
  return path.join(JARS, found.sort().pop());
}

const answers = (url) => fetch(url).then(() => true, () => false);

async function main() {
  const urls = [`http://127.0.0.1:${PORT}/`, `http://127.0.0.1:${PORT + 1}/.json?ns=demo-x`];
  if ((await Promise.all(urls.map(answers))).some(Boolean)) {
    throw new Error(`Port ${PORT} or ${PORT + 1} is in use. Set EMULATOR_PORT.`);
  }
  const emulators = ["cloud-firestore-emulator", "firebase-database-emulator"].map((prefix, i) =>
    spawn(java(), ["-jar", jar(prefix), "--host", "127.0.0.1", "--port", String(PORT + i)],
      { cwd: os.tmpdir(), stdio: "ignore" }));
  process.on("exit", () => emulators.forEach((p) => p.kill()));
  for (const signal of ["SIGINT", "SIGTERM"]) process.on(signal, () => process.exit(1));

  const deadline = Date.now() + 60000;
  while (!(await Promise.all(urls.map(answers))).every(Boolean)) {
    if (Date.now() > deadline) throw new Error("The emulators did not start");
    await new Promise((resolve) => setTimeout(resolve, 200));
  }
  const names = process.argv.slice(2);
  const files = fs.readdirSync(__dirname).filter((f) => f.endsWith(".test.js"))
    .filter((f) => !names.length || names.includes(f.replace(".test.js", "")))
    .map((f) => path.join(__dirname, f));
  if (!files.length) throw new Error("No such test");
  const tests = spawn(process.execPath, ["--test", "--test-force-exit", ...files],
    { stdio: "inherit", env: { ...process.env, EMULATOR_PORT: String(PORT) } });
  tests.on("exit", (code) => process.exit(code ?? 1));
}

main().catch((e) => {
  console.error(e.message);
  process.exit(1);
});
