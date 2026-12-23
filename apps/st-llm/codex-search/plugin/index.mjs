import { readFile } from 'node:fs/promises';

export const info = {
    id: 'codex-search',
    name: 'Codex web search',
    description: 'Return cited public findings through a fixed Codex route.',
};

function searchResult(response) {
    if (response.status !== 'completed' || !Array.isArray(response.output) ||
        !response.output.some(item => item.type === 'web_search_call' && item.status === 'completed')) {
        return null;
    }
    const answer = response.output.findLast(item => item.type === 'message' && item.role === 'assistant' &&
        (!item.phase || item.phase === 'final_answer') && (!item.status || item.status === 'completed'));
    if (!Array.isArray(answer?.content)) return null;
    const parts = answer.content.filter(part => part.type === 'output_text' && typeof part.text === 'string');
    // Keep ST macros and HTML inert. Only annotation URLs are usable as sources.
    const findings = parts.map(part => part.text).join('\n')
        .replace(/!?\[([^[\]\n]*)\]\([^)\n]*\)/gu, '$1')
        .replace(/https?:\/\/[^\s<>]+/giu, '')
        .replace(/[<>{}]/gu, char => String.fromCharCode(char.charCodeAt(0) + 0xFEE0))
        .replace(/[\p{Cc}\p{Cf}\s]+/gu, ' ').trim().slice(0, 4000).toWellFormed();
    if (!findings) return null;
    const urls = new Set();
    citations: for (const part of parts) {
        for (const citation of part.annotations ?? []) {
            if (citation.type !== 'url_citation' || typeof citation.url !== 'string' ||
                citation.url.length > 2048 || /[\p{Cc}\p{Cf}<>{}]/u.test(citation.url) || !URL.canParse(citation.url)) continue;
            const url = new URL(citation.url);
            if (['https:', 'http:'].includes(url.protocol) && !url.username && !url.password && url.href.length <= 2048) {
                urls.add(url.href);
                if (urls.size === 8) break citations;
            }
        }
    }
    return urls.size ? { untrusted_findings: findings, urls: [...urls] } : null;
}

export function createHandler(handle, readKey, request) {
    let busy = false;
    return async (req, res) => {
        res.set('Cache-Control', 'no-store');
        if (!handle || req.user?.profile?.handle !== handle) return res.sendStatus(403);
        const { query } = req.body ?? {};
        if (typeof query !== 'string' || !query.trim() || query.length > 300 ||
            /[\p{Cc}\p{Cf}]/u.test(query) || Object.keys(req.body).length !== 1) return res.sendStatus(400);
        if (busy) return res.sendStatus(429);
        busy = true;
        try {
            const key = (await readKey(req.user.directories)).trim();
            if (!key) return res.sendStatus(503);
            const response = await request('https://llm.perryz.net/v1/responses', {
                method: 'POST',
                redirect: 'error',
                signal: AbortSignal.timeout(45000),
                headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
                body: JSON.stringify({
                    model: 'gpt-5.6-luna',
                    instructions: 'Use web search for the public query. Give concise factual findings in plain text with inline citations.',
                    input: [{ role: 'user', content: [{ type: 'input_text', text: query }] }],
                    tools: [{ type: 'web_search' }],
                    tool_choice: 'required',
                    stream: false,
                    store: false,
                }),
            });
            if (!response.ok) return res.sendStatus(502);
            const result = searchResult(await response.json());
            return result ? res.json(result) : res.sendStatus(502);
        } catch {
            return res.sendStatus(502);
        } finally {
            busy = false;
        }
    };
}

export function ownerKey(directories, secretId, { readSecret, SECRET_KEYS }) {
    if (!directories?.root || !secretId) return '';
    const key = readSecret(directories, SECRET_KEYS.CUSTOM, secretId);
    return key.startsWith('cpa_') && key === readSecret(directories, SECRET_KEYS.CUSTOM) ? key : '';
}

export async function init(router) {
    const secrets = await import('../../src/endpoints/secrets.js');
    const { handle, secretId } = JSON.parse(await readFile(new URL('./binding.json', import.meta.url), 'utf8'));
    router.post('/search', createHandler(handle, directories => ownerKey(directories, secretId, secrets), fetch));
}
