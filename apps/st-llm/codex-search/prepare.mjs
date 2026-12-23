// Run as the ST service user from the application root, via Ansible stdin.
import assert from 'node:assert/strict';
import { existsSync, lstatSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { setConfigFilePath } from './src/util.js';

const [handle, mode] = process.argv.slice(2);
assert.match(handle, /^[a-zA-Z0-9_-]+$/);
const root = '/var/lib/sillytavern/data/' + handle;
const plugin = 'plugins/codex-search';
const binding = plugin + '/binding.json';
const extension = root + '/extensions/codex-search';

function checkDirectory(path, allowed) {
    assert(lstatSync(path).isDirectory());
    for (const entry of readdirSync(path, { withFileTypes: true })) {
        assert(allowed.includes(entry.name) && (entry.name === 'codex-search' ? entry.isDirectory() : entry.isFile()),
            'Unexpected plugin or extension entry. Review before enabling server plugins.');
    }
}

checkDirectory('plugins', ['.gitkeep', 'package.json', 'codex-search']);
if (existsSync(plugin)) {
    checkDirectory(plugin, ['binding.json', 'index.mjs']);
    assert(existsSync(binding), 'Unmanaged server plugin already exists');
}
assert(lstatSync(root).isDirectory() && lstatSync(root + '/extensions').isDirectory());
assert(lstatSync(root + '/secrets.json').isFile());
if (existsSync(extension)) {
    assert(existsSync(binding), 'Unmanaged extension already exists');
    checkDirectory(extension, ['manifest.json', 'index.js']);
}
assert(!existsSync('public/scripts/extensions/third-party/codex-search'));
setConfigFilePath('/etc/sillytavern/config.yaml');
const { SecretManager, SECRET_KEYS } = await import('./src/endpoints/secrets.js');
const manager = new SecretManager({ root });
const active = manager.getSecretState()[SECRET_KEYS.CUSTOM]?.filter(record => record.active);
assert(active?.length === 1 && active[0].id && manager.readSecret(SECRET_KEYS.CUSTOM).startsWith('cpa_'),
    'Expected one active custom CPA key');
const secretId = active[0].id;
if (existsSync(binding)) {
    const saved = JSON.parse(readFileSync(binding, 'utf8'));
    assert(saved.handle === handle && saved.secretId === secretId, 'Owner or key changed. Review before rebinding.');
} else {
    if (mode === 'apply') {
        if (!existsSync(plugin)) mkdirSync(plugin, { mode: 0o700 });
        writeFileSync(binding, JSON.stringify({ handle, secretId }), { flag: 'wx', mode: 0o600 });
    }
    console.log('New binding');
}
