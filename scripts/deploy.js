#!/usr/bin/env node
/**
 * The only supported way to deploy.
 *
 *   node scripts/deploy.js staging firestore:rules
 *   node scripts/deploy.js staging functions:createPaymentOrder
 *
 * Runs the tests, names the project, and deploys only after its ID is typed.
 * firebase.json calls this with --check, so a plain "firebase deploy" stops.
 */
const { execSync } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const readline = require("node:readline/promises");

const root = path.join(__dirname, "..");

function checkDeploy(name, aliases, { branch, dirty, typed }) {
  const project = Object.hasOwn(aliases, name ?? "") ? aliases[name] : null;
  if (!project) throw new Error(`Environment "${name}" is not set up in .firebaserc.`);
  if (name === "production") {
    if (branch !== "main") throw new Error("Production is deployed from main only.");
    if (dirty) throw new Error("There are uncommitted changes. Commit them first.");
  }
  if (typed !== project) throw new Error("The project ID did not match. Nothing was deployed.");
  return project;
}

/** True only inside a deploy that this script started for the same project. */
const startedHere = (env) => Boolean(env.GCLOUD_PROJECT) && env.LIVORA_DEPLOY === env.GCLOUD_PROJECT;

async function main([name, only]) {
  if (name === "--check") {
    if (startedHere(process.env)) return;
    throw new Error("Use: node scripts/deploy.js <environment> <what>. Nothing was deployed.");
  }
  if (!/^[\w:,-]+$/.test(only ?? "")) {
    throw new Error("Say what to deploy, for example: node scripts/deploy.js staging firestore:rules");
  }
  const read = (command) => execSync(command, { cwd: root, encoding: "utf8" }).trim();
  const run = (command, cwd = root, env = process.env) => execSync(command, { cwd, env, stdio: "inherit" });
  const { projects } = JSON.parse(fs.readFileSync(path.join(root, ".firebaserc"), "utf8"));
  const state = {
    branch: read("git branch --show-current"),
    dirty: read("git status --porcelain --untracked-files=no") !== "",
  };
  // Refuse early, before the tests and the question
  checkDeploy(name, projects, { ...state, typed: projects[name] });
  run("npm test", path.join(root, "functions"));
  run("npm run test:emulator", path.join(root, "functions"));
  run("flutter test");

  console.log(`\nCommit ${read("git rev-parse --short HEAD")}${state.dirty ? " plus uncommitted changes" : ""}`);
  console.log(`About to deploy ${only} to ${name.toUpperCase()}: ${projects[name]}`);
  const prompt = readline.createInterface({ input: process.stdin, output: process.stdout });
  const typed = await prompt.question("Type the project ID to continue: ");
  prompt.close();
  const project = checkDeploy(name, projects, { ...state, typed: typed.trim() });
  run(`firebase deploy --project ${project} --only ${only}`, root, { ...process.env, LIVORA_DEPLOY: project });
}

module.exports = { checkDeploy, startedHere };
if (require.main === module) {
  main(process.argv.slice(2)).catch((e) => {
    console.error(e.message);
    process.exit(2); // On Windows, Firebase prints a crash for exit code 1
  });
}
