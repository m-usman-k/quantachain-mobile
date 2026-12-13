// Generates docs/BACKEND_API_REFERENCE.md from docs/openapi_quantachain.json
const fs = require('fs');
const path = require('path');

const specPath = path.join(__dirname, '..', 'docs', 'openapi_quantachain.json');
const spec = JSON.parse(fs.readFileSync(specPath, 'utf8'));
const outPath = path.join(__dirname, '..', 'docs', 'BACKEND_API_REFERENCE.md');

const METHODS = ['get', 'post', 'put', 'patch', 'delete', 'options', 'head'];

function refName(schema) {
  return schema && schema.$ref ? schema.$ref.split('/').pop() : '';
}
function typeOf(schema, depth = 0) {
  if (!schema) return 'any';
  if (depth > 6) return '…';
  if (schema.$ref) return refName(schema);
  if (schema.type === 'array') return 'array<' + typeOf(schema.items, depth + 1) + '>';
  if (schema.anyOf) return schema.anyOf.map((s) => typeOf(s, depth + 1)).join(' \\| ');
  if (schema.oneOf) return schema.oneOf.map((s) => typeOf(s, depth + 1)).join(' \\| ');
  if (schema.allOf) return schema.allOf.map((s) => typeOf(s, depth + 1)).join(' & ');
  if (schema.enum) return 'enum(' + schema.enum.map((v) => JSON.stringify(v)).join(', ') + ')';
  let t = schema.type || 'object';
  if (schema.format) t += ` (${schema.format})`;
  if (schema.type === 'object' && schema.additionalProperties) {
    t += '<' + typeOf(schema.additionalProperties, depth + 1) + '>';
  }
  return t;
}
function constraints(schema) {
  if (!schema) return '';
  const bits = [];
  if (schema.default !== undefined) bits.push(`default=${JSON.stringify(schema.default)}`);
  if (schema.minimum !== undefined) bits.push(`min=${schema.minimum}`);
  if (schema.maximum !== undefined) bits.push(`max=${schema.maximum}`);
  if (schema.minLength !== undefined) bits.push(`minLen=${schema.minLength}`);
  if (schema.maxLength !== undefined) bits.push(`maxLen=${schema.maxLength}`);
  if (schema.pattern) bits.push(`pattern=${schema.pattern}`);
  if (schema.nullable) bits.push('nullable');
  return bits.join(', ');
}
function desc(schema) {
  if (!schema || !schema.description) return '';
  return schema.description.replace(/\n+/g, ' ').replace(/\|/g, '\\|').slice(0, 160);
}

function bodySchema(operation) {
  const rb = operation.requestBody;
  if (!rb) return null;
  const content = rb.content || {};
  const json = content['application/json'] || content[Object.keys(content)[0]];
  if (!json) return null;
  return json.schema || null;
}

function responseSchema(resp) {
  const content = resp.content || {};
  const json = content['application/json'] || content[Object.keys(content)[0]];
  return json ? json.schema : null;
}

// Collect operations grouped by tag
const byTag = {};
let opCount = 0;
for (const [p, ms] of Object.entries(spec.paths || {})) {
  for (const m of METHODS) {
    const op = ms[m];
    if (!op) continue;
    opCount++;
    const tag = (op.tags && op.tags[0]) || 'untagged';
    (byTag[tag] = byTag[tag] || []).push({ path: p, method: m, op });
  }
}
for (const t of Object.keys(byTag)) {
  byTag[t].sort((a, b) => a.path.localeCompare(b.path) || a.method.localeCompare(b.method));
}

const lines = [];
const now = new Date().toISOString();
lines.push('# QuantaChain Backend — FastAPI API Reference');
lines.push('');
lines.push('> Auto-generated from the live OpenAPI 3.1 spec at `https://16.16.208.80.nip.io/openapi.json`.');
lines.push('> Source docs: `https://16.16.208.80.nip.io/docs` (Swagger UI) · `https://16.16.208.80.nip.io/redoc` (ReDoc).');
lines.push(`> Generated: ${now}`);
lines.push('');
lines.push('## Overview');
lines.push('');
lines.push(`- **Title:** ${spec.info.title}`);
lines.push(`- **Version:** ${spec.info.version}`);
lines.push(`- **OpenAPI:** ${spec.openapi}`);
lines.push(`- **Base URL:** \`http://16.16.208.80\` (no \`servers\` block in spec)`);
lines.push(`- **Paths:** ${Object.keys(spec.paths || {}).length} · **Operations:** ${opCount} · **Tags:** ${Object.keys(byTag).length} · **Schemas:** ${Object.keys(spec.components?.schemas || {}).length}`);
lines.push('- **Auth:** HTTP Bearer JWT (`HTTPBearer`). Public routes are `/health*`, `/api/v1/auth/register`, `/api/v1/auth/login`, `/api/v1/auth/refresh`, `/api/v1/auth/password/forgot`, `/api/v1/auth/password/reset`, `/api/v1/auth/mfa/verify`.');
lines.push('- **Path convention:** the Flutter client calls the `/api/v1/*` prefixed routes (`BackendConfig.apiVersion = /api/v1`). Unprefixed `/health*` probes are infra-only.');
lines.push('');
lines.push('### Base URL / client note');
lines.push('');
lines.push('`lib/core/backend/backend_gateway.dart` sets `restBaseUrl` from `API_BASE_URL` and appends `/api/v1`.');
lines.push('To target this backend, run with:');
lines.push('');
lines.push('```bash');
lines.push('flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://16.16.208.80.nip.io --dart-define=WS_BASE_URL=wss://16.16.208.80.nip.io');
lines.push('```');
lines.push('');
lines.push('### Security scheme');
lines.push('');
const schemes = spec.components?.securitySchemes || {};
for (const [name, s] of Object.entries(schemes)) {
  lines.push(`- **${name}** — type \`${s.type}\`${s.scheme ? `, scheme \`${s.scheme}\`` : ''}${s.bearerFormat ? `, format \`${s.bearerFormat}\`` : ''}`);
}
lines.push('');
lines.push('### Module index');
lines.push('');
lines.push('| Tag | Operations |');
lines.push('|---|---|');
for (const t of Object.keys(byTag).sort()) lines.push(`| [${t}](#${t.toLowerCase()}) | ${byTag[t].length} |`);
lines.push('');

// Quick endpoint matrix
lines.push('## Endpoint matrix');
lines.push('');
lines.push('| Method | Path | Summary | Tag |');
lines.push('|---|---|---|---|');
for (const t of Object.keys(byTag).sort()) {
  for (const { path: p, method, op } of byTag[t]) {
    const summary = (op.summary || '').replace(/\|/g, '\\|');
    lines.push(`| \`${method.toUpperCase()}\` | \`${p}\` | ${summary} | ${t} |`);
  }
}
lines.push('');

// Per-tag detail
for (const t of Object.keys(byTag).sort()) {
  lines.push(`## ${t}`);
  lines.push('');
  for (const { path: p, method, op } of byTag[t]) {
    lines.push(`### \`${method.toUpperCase()} ${p}\``);
    lines.push('');
    if (op.summary) lines.push(`**Summary:** ${op.summary}`);
    if (op.operationId) lines.push(`**operationId:** \`${op.operationId}\``);
    if (op.deprecated) lines.push('**DEPRECATED**');
    const sec = op.security;
    if (sec && sec.length === 0) lines.push('**Auth:** public');
    lines.push('');
    // parameters
    const params = op.parameters || [];
    if (params.length) {
      lines.push('**Parameters:**');
      lines.push('');
      lines.push('| Name | In | Required | Type | Notes |');
      lines.push('|---|---|---|---|---|');
      for (const prm of params) {
        const sc = prm.schema || {};
        lines.push(`| \`${prm.name}\` | ${prm.in} | ${prm.required ? 'yes' : 'no'} | ${typeOf(sc)} | ${constraints(sc)} ${desc(prm)} |`.trim());
      }
      lines.push('');
    }
    // request body
    const bs = bodySchema(op);
    if (bs) {
      lines.push(`**Request body:** \`${typeOf(bs)}\``);
      const rn = refName(bs);
      if (rn && spec.components.schemas[rn]?.properties) {
        const req = spec.components.schemas[rn].required || [];
        lines.push('');
        lines.push('| Field | Type | Required | Notes |');
        lines.push('|---|---|---|---|');
        for (const [pn, ps] of Object.entries(spec.components.schemas[rn].properties)) {
          lines.push(`| \`${pn}\` | ${typeOf(ps)} | ${req.includes(pn) ? 'yes' : 'no'} | ${constraints(ps)} ${desc(ps)} |`.trim());
        }
      }
      lines.push('');
    }
    // responses
    const responses = op.responses || {};
    if (Object.keys(responses).length) {
      lines.push('**Responses:**');
      lines.push('');
      lines.push('| Status | Schema | Description |');
      lines.push('|---|---|---|');
      for (const [code, r] of Object.entries(responses)) {
        const rs = responseSchema(r);
        lines.push(`| ${code} | ${rs ? typeOf(rs) : '—'} | ${(r.description || '').replace(/\|/g, '\\|')} |`);
      }
      lines.push('');
    }
  }
}

// Schemas
lines.push('## Component schemas');
lines.push('');
const schemas = spec.components?.schemas || {};
lines.push(`Total: ${Object.keys(schemas).length}. Field types below; `+"`?`"+` marks optional.`);
lines.push('');
for (const name of Object.keys(schemas).sort()) {
  const s = schemas[name];
  lines.push(`### ${name}`);
  lines.push('');
  if (s.description) lines.push(s.description.replace(/\n+/g, ' '));
  const required = s.required || [];
  if (s.enum) {
    lines.push(`**Enum:** ${s.enum.map((v) => `\`${JSON.stringify(v)}\``).join(', ')}`);
    lines.push('');
    continue;
  }
  if (s.type !== 'object' && !s.properties) {
    lines.push(`**Type:** ${typeOf(s)}`);
    lines.push('');
    continue;
  }
  const props = s.properties || {};
  if (Object.keys(props).length) {
    lines.push('| Field | Type | Req | Notes |');
    lines.push('|---|---|---|---|');
    for (const [pn, ps] of Object.entries(props)) {
      lines.push(`| \`${pn}\` | ${typeOf(ps)} | ${required.includes(pn) ? 'yes' : ''} | ${constraints(ps)} ${desc(ps)} |`.trim());
    }
  }
  lines.push('');
}

fs.writeFileSync(outPath, lines.join('\n') + '\n', 'utf8');
console.log('Wrote', outPath, '·', lines.length, 'lines');
console.log('Tags:', Object.keys(byTag).sort().join(', '));
console.log('Operations:', opCount, '· Schemas:', Object.keys(schemas).length);
