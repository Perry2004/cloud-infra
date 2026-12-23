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

const failures = new Set(['error', 'response.error', 'response.failed', 'response.incomplete', 'response.cancelled']);

// Only a terminal Responses envelope can supply findings and citations.
async function streamResult(body, signal, progress) {
    const phases = new Set();
    let lastSequence = -1;
    let pending = '';
    let endedCR = false;
    const text = body.pipeThrough(new TextDecoderStream('utf-8', { fatal: true }), { signal });
    for await (const chunk of text) {
        signal.throwIfAborted();
        // A CRLF pair may span chunks. Dispatch only at a complete SSE blank line.
        const piece = endedCR && chunk.startsWith('\n') ? chunk.slice(1) : chunk;
        endedCR = chunk.endsWith('\r');
        const frames = (pending + piece.replace(/\r\n?/g, '\n')).split('\n\n');
        pending = frames.pop();
        if (pending.length > 4 * 1024 * 1024) return null;
        for (const frame of frames) {
            const lines = frame.split('\n');
            const name = lines.find(line => line.startsWith('event:'))?.slice(6).trim();
            if (failures.has(name)) return null;
            if (/^(ping|keep-?alive)$/i.test(name)) continue;
            const data = lines.filter(line => line.startsWith('data:'))
                .map(line => line.slice(5).trimStart()).join('\n').trim();
            if (!data || /^(ping|keep-?alive)$/i.test(data)) continue;
            if (data === '[DONE]') return null;
            const event = JSON.parse(data);
            const type = event?.type ?? name;
            if (failures.has(type) || event?.error || event?.response?.error) return null;
            if (type === 'response.completed') return searchResult(event.response);
            if (Number.isInteger(event?.sequence_number)) {
                if (event.sequence_number <= lastSequence) continue;
                lastSequence = event.sequence_number;
            }

            if (type === 'response.output_text.delta' && typeof event?.delta === 'string' && event.delta.trim()) {
                progress();
                continue;
            }
            // CPA can announce the same search phase via both item and search events.
            const phase = /^response\.output_item\.(added|done)$/.test(type) && event?.item?.type === 'web_search_call'
                ? event.item.status : /^response\.web_search_call\.(\w+)$/.exec(type)?.[1];
            if (!['in_progress', 'searching', 'completed'].includes(phase)) continue;
            const key = [event.item_id ?? event.item?.id ?? event.output_index, phase].join(':');
            if (!phases.has(key)) {
                phases.add(key);
                progress();
            }
        }
    }
    return null;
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
        const controller = new AbortController();
        const abort = () => controller.abort();
        let idle;
        const progress = () => {
            clearTimeout(idle);
            idle = setTimeout(abort, 60_000);
        };
        res.once('close', abort);
        progress();
        try {
            const key = (await readKey(req.user.directories)).trim();
            controller.signal.throwIfAborted();
            if (!key) return res.sendStatus(503);
            const response = await request('https://llm.perryz.net/v1/responses', {
                method: 'POST',
                redirect: 'error',
                signal: controller.signal,
                headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json', Accept: 'text/event-stream' },
                body: JSON.stringify({
                    model: 'gpt-5.6-luna',
                    instructions: 'Use web search for the public query. Give concise factual findings in plain text with inline citations.',
                    input: [{ role: 'user', content: [{ type: 'input_text', text: query }] }],
                    tools: [{ type: 'web_search' }],
                    tool_choice: 'required',
                    stream: true,
                    store: false,
                }),
            });
            if (!response.ok || !/^text\/event-stream(?:;|$)/i.test(response.headers.get('content-type'))) {
                await response.body?.cancel();
                return res.sendStatus(502);
            }
            const result = await streamResult(response.body, controller.signal, progress);
            return result ? res.json(result) : res.sendStatus(502);
        } catch {
            if (!res.destroyed) return res.sendStatus(controller.signal.aborted ? 504 : 502);
        } finally {
            clearTimeout(idle);
            res.off('close', abort);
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
