#!/usr/bin/env node
/**
 * Luna's images on Docker Hub: the images docker compose builds, tagged and
 * pushed one repository per service (<namespace>/luna-<service>).
 *
 *   node dockerhub.mjs <namespace> <tag> [service...]  tag and push (all services without names)
 *
 *   e.g.  node dockerhub.mjs alexandershibisty 0.3.1                 every image as :0.3.1
 *         node dockerhub.mjs alexandershibisty 0.3.1 pages forms     two of them
 *         node dockerhub.mjs alexandershibisty 0.3.1 --build --latest
 *
 * Services: dashboard auth pages files forms nginx mail postgres
 *   (postgres is always :18, the PostgreSQL version it is built on).
 *
 *   node dockerhub.mjs <namespace> --readme [service...]   only the repositories' pages
 *
 * Flags:
 *   --build     docker compose build those services first
 *   --latest    push :latest too
 *   --readme    also set each repository's description and overview on Docker Hub
 *               from docker/hub/<repository>.short and .md; needs DOCKERHUB_TOKEN (a
 *               personal access token with "Read, Write, Delete": changing a
 *               repository's page needs it) and DOCKERHUB_USERNAME (default: the namespace)
 *   --dry       only show what would be done
 *
 * First: docker login (as <namespace>, or an account that can push to it).
 * The repositories are made on the first push (public, Docker Hub's
 * default for a free account; make them private on hub.docker.com if
 * needed). The images are of this machine's architecture (amd64 here); a
 * cluster of arm64 nodes needs them built with docker buildx.
 *
 * No dependencies, Node 18+. Works in Windows (cmd/PowerShell) and in bash.
 */
import { spawnSync } from 'node:child_process';
import { readFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));

// service → the local image docker compose builds, its compose service, Docker Hub repository
const SERVICES = {
  dashboard: { image: 'luna-dashboard:local', compose: 'luna-dashboard', repo: 'luna-dashboard' },
  auth: { image: 'luna-auth:local', compose: 'luna-auth', repo: 'luna-auth' },
  pages: { image: 'luna-pages:local', compose: 'luna-pages', repo: 'luna-pages' },
  files: { image: 'luna-files:local', compose: 'luna-files', repo: 'luna-files' },
  forms: { image: 'luna-forms:local', compose: 'luna-forms', repo: 'luna-forms' },
  vault: { image: 'luna-vault:local', compose: 'luna-vault', repo: 'luna-vault' },
  nginx: { image: 'luna-nginx:local', compose: 'nginx', repo: 'luna-nginx' },
  mail: { image: 'luna-mail:latest', compose: 'mail', repo: 'luna-mail' },
  postgres: { image: 'luna-postgres:18', compose: 'postgres', repo: 'luna-postgres', fixedTag: '18' },
};

const args = process.argv.slice(2);
const flags = new Set(args.filter((a) => a.startsWith('--')));
const [namespace, tag, ...names] = args.filter((a) => !a.startsWith('--'));
const DRY = flags.has('--dry');

const usage = () => {
  console.error('usage: node dockerhub.mjs <namespace> <tag> [service...] [--build] [--latest] [--readme] [--dry]');
  console.error('       node dockerhub.mjs <namespace> --readme [service...] [--dry]');
  console.error('services: ' + Object.keys(SERVICES).join(' '));
  process.exit(2);
};
for (const f of flags) if (!['--build', '--latest', '--dry', '--readme'].includes(f)) usage();
// --readme without a tag: the first name after the namespace is a service.
const README_ONLY = flags.has('--readme') && !!tag && !!SERVICES[tag.replace(/^luna-/, '')];
if (README_ONLY) names.unshift(tag);
const PUSH = !!tag && !README_ONLY;
if (!namespace || (!tag && !flags.has('--readme'))) usage();
if (!/^[a-z0-9]+(?:[._-][a-z0-9]+)*$/.test(namespace)) {
  console.error(`dockerhub: "${namespace}" is not a Docker Hub namespace (lowercase letters, digits, . _ -)`);
  process.exit(2);
}
if (!README_ONLY && tag && !/^[\w][\w.-]{0,127}$/.test(tag)) {
  console.error(`dockerhub: "${tag}" is not a valid tag`);
  process.exit(2);
}
const unknown = names.filter((n) => !SERVICES[n.replace(/^luna-/, '')]);
if (unknown.length) {
  console.error(`dockerhub: unknown service(s): ${unknown.join(', ')}`);
  usage();
}
const chosen = (names.length ? names.map((n) => n.replace(/^luna-/, '')) : Object.keys(SERVICES)).filter((n, i, a) => a.indexOf(n) === i);

function docker(cmdArgs, { quiet = false } = {}) {
  if (!quiet) console.log(`  $ docker ${cmdArgs.join(' ')}`);
  if (DRY && !quiet) return 0;
  const r = spawnSync('docker', cmdArgs, { cwd: root, stdio: quiet ? 'ignore' : 'inherit' });
  if (r.error) {
    console.error(`dockerhub: docker: ${r.error.message}`);
    process.exit(1);
  }
  return r.status;
}

if (PUSH && docker(['version'], { quiet: true }) !== 0) {
  console.error('dockerhub: docker is not running');
  process.exit(1);
}

if (PUSH && flags.has('--build')) {
  console.log('=== docker compose build');
  if (docker(['compose', 'build', ...chosen.map((n) => SERVICES[n].compose)]) !== 0) process.exit(1);
}

const pushed = [];
const failed = [];
for (const n of PUSH ? chosen : []) {
  const s = SERVICES[n];
  console.log(`=== ${n}`);
  if (!DRY && docker(['image', 'inspect', s.image], { quiet: true }) !== 0) {
    console.log(`  ${s.image} is not built here: docker compose build ${s.compose} (or --build); skipped`);
    failed.push(n);
    continue;
  }
  const tags = [s.fixedTag || tag];
  if (flags.has('--latest') && !tags.includes('latest')) tags.push('latest');
  let ok = true;
  for (const t of tags) {
    const dst = `${namespace}/${s.repo}:${t}`;
    if (docker(['tag', s.image, dst]) !== 0 || docker(['push', dst]) !== 0) {
      ok = false;
      break;
    }
    pushed.push(dst);
  }
  if (!ok) failed.push(n);
}

// The repositories' pages on Docker Hub: the short description and the overview.
if (flags.has('--readme')) {
  const user = process.env.DOCKERHUB_USERNAME || namespace;
  const secret = process.env.DOCKERHUB_TOKEN;
  if (!secret && !DRY) {
    console.error('dockerhub: --readme needs DOCKERHUB_TOKEN (a personal access token, Read & Write)');
    process.exit(1);
  }
  let token = null;
  if (!DRY) {
    let r = await fetch('https://hub.docker.com/v2/auth/token', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ identifier: user, secret }),
    });
    if (r.ok) token = (await r.json()).access_token;
    else {
      r = await fetch('https://hub.docker.com/v2/users/login', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ username: user, password: secret }),
      });
      if (r.ok) token = (await r.json()).token;
    }
    if (!token) {
      console.error(`dockerhub: Docker Hub did not accept ${user}'s token (HTTP ${r.status})`);
      process.exit(1);
    }
  }
  for (const n of chosen) {
    const repo = SERVICES[n].repo;
    const md = join(root, 'docker', 'hub', `${repo}.md`);
    const short = join(root, 'docker', 'hub', `${repo}.short`);
    if (!existsSync(md)) {
      console.log(`  ${repo}: no docker/hub/${repo}.md; skipped`);
      continue;
    }
    const body = {
      full_description: readFileSync(md, 'utf8').replace(/\r\n/g, '\n').slice(0, 25000),
      ...(existsSync(short) ? { description: readFileSync(short, 'utf8').trim().slice(0, 100) } : {}),
    };
    console.log(`  readme ${namespace}/${repo}`);
    if (DRY) continue;
    const r = await fetch(`https://hub.docker.com/v2/repositories/${namespace}/${repo}/`, {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify(body),
    });
    if (r.ok) pushed.push(`${namespace}/${repo} (overview)`);
    else {
      console.log(`  ${repo}: HTTP ${r.status} ${(await r.text()).slice(0, 200)}`);
      if (r.status === 403) console.log('    the token cannot change repositories: Docker Hub wants a personal access token with "Read, Write, Delete"');
      if (r.status === 404) console.log('    no such repository yet: push its image first');
      failed.push(`${n} (overview)`);
    }
  }
}

console.log('');
if (pushed.length) console.log(`${DRY ? 'Would push' : 'Pushed'}:\n  ${pushed.join('\n  ')}`);
if (failed.length) {
  const images = failed.filter((f) => !f.endsWith('(overview)'));
  console.log(`Not done: ${failed.join(', ')}${DRY || !images.length ? '' : ' (images: docker login? built?)'}`);
  process.exit(1);
}
