# ![Clew. Follow the thread.](assets/clew-banner.svg)

<h3 align="center">The database for context.</h3>

<p align="center">
  <a href="https://github.com/clewdb/releases/releases"><img src="https://img.shields.io/github/v/release/clewdb/releases?include_prereleases&filter=v*&label=release" alt="Newest release"></a>
  <img src="https://img.shields.io/badge/status-preview-yellow" alt="Status: preview">
  <img src="https://img.shields.io/badge/platforms-Linux%20%7C%20macOS-lightgrey" alt="Platforms: Linux and macOS">
  <a href="#license"><img src="https://img.shields.io/badge/license-BSL%201.1-blue" alt="License: BSL 1.1"></a>
</p>

<p align="center">
  <a href="https://www.clewdb.com">Website</a> ·
  <a href="https://www.clewdb.com/docs/">Docs</a> ·
  <a href="#install">Install</a> ·
  <a href="#try-it-in-five-minutes">Try it</a> ·
  <a href="../../issues">Issues</a>
</p>

---

Clew is a context graph: one database for how things connect and what happened to them over
time. It keeps every relationship and your newest data in memory, keeps years of events on
low-cost storage, and answers across both in one query.

One query can search text, follow links many hops deep and count events in a time window. That
is the context an analyst, an investigation or an AI agent needs, without stitching three systems
together. Clew runs on one node or on a cluster.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/clewdb/clew/main/install.sh | sh
```

The script installs the newest release for Linux (x86-64 or ARM64) or macOS (Apple silicon) into
`~/.local/bin`, and checks its SHA-256 first. To pick a folder or a version, set
`CLEW_INSTALL_DIR` or `CLEW_VERSION`.

You can also download an archive yourself from
[the releases page](https://github.com/clewdb/releases/releases).

## Try it in five minutes

Start a node:

```bash
clew start
```

```text
Clew is ready at http://127.0.0.1:5225. The console is at http://127.0.0.1:5225/.
```

In a second terminal, describe your data. Here it is bank accounts, and payments between them:

```bash
curl -s -XPUT localhost:5225/_schema/entity/Account -H 'Content-Type: application/json' \
  -d '{"key": "id", "properties": {"id": {"type": "keyword"}, "owner": {"type": "keyword"}}}'

curl -s -XPUT localhost:5225/_schema/relationship/PAID -H 'Content-Type: application/json' \
  -d '{"kind": "event", "from": "Account", "to": "Account", "time_field": "ts",
       "properties": {"ts": {"type": "date"}, "amount": {"type": "double"}, "memo": {"type": "text"}}}'
```

Load some data:

```bash
curl -s -XPOST localhost:5225/_bulk -H 'Content-Type: application/x-ndjson' --data-binary @- <<'EOF'
{"entity":{"label":"Account"}}
{"id":"acme","owner":"Acme Ltd"}
{"entity":{"label":"Account"}}
{"id":"bolt","owner":"Bolt Supplies"}
{"entity":{"label":"Account"}}
{"id":"cara","owner":"Cara Jones"}
{"entity":{"label":"Account"}}
{"id":"dan","owner":"Dan Smith"}
{"event":{"type":"PAID","from":"acme","to":"bolt"}}
{"ts":"2026-11-30T09:15:00Z","amount":1200,"memo":"invoice 4471 office chairs"}
{"event":{"type":"PAID","from":"bolt","to":"cara"}}
{"ts":"2026-11-30T11:40:00Z","amount":1150,"memo":"consulting refund"}
{"event":{"type":"PAID","from":"cara","to":"dan"}}
{"ts":"2026-11-30T12:05:00Z","amount":1100,"memo":"loan repayment"}
{"event":{"type":"PAID","from":"acme","to":"dan"}}
{"ts":"2026-11-29T16:00:00Z","amount":80,"memo":"invoice 4502 coffee"}
EOF
```

New data is ready to query about a second after the load.

**Search the text.** Find the payments that mention an invoice, on 30 November or later:

```bash
clew query "MATCH (a:Account)-[p:PAID]->(b:Account)
            WHERE search(p, 'memo:invoice') AND p.ts >= datetime('2026-11-30T00:00:00Z')
            RETURN a.owner AS payer, b.owner AS payee, p.amount AS amount"
```

```text
payer    | payee         | amount
---------+---------------+-------
Acme Ltd | Bolt Supplies | 1200.0
```

**Follow the money.** Start from the payment for invoice 4471 and follow the next payments:

```bash
clew query "MATCH (a:Account)-[p:PAID]->(:Account)-[:PAID*1..2]->(x:Account)
            WHERE search(p, 'memo:\"invoice 4471\"')
            RETURN a.owner AS from, x.owner AS money_reached"
```

```text
from     | money_reached
---------+--------------
Acme Ltd | Cara Jones
Acme Ltd | Dan Smith
```

One query found the payment by its text and then followed it two more hops. That is the core of
Clew: search, links and time in one step.

**Look at it.** Open the console at <http://127.0.0.1:5225/>. It asks you to make an admin
account at the first visit. Then you can run queries and see their plans, search the events, see
the history of a record over time, and import CSV files.

To start again with no data, stop the node with Ctrl-C and delete the `data` folder.

## Connect your app

| Use | Address |
|---|---|
| Cypher over HTTP | `POST http://127.0.0.1:5225/_cypher` |
| Bulk writes over HTTP | `POST http://127.0.0.1:5225/_bulk` |
| Cypher drivers (Bolt) | `bolt://127.0.0.1:7687` |
| Search clients (Elasticsearch API) | `http://127.0.0.1:9200` |
| Web console | `http://127.0.0.1:5225/` |

```bash
curl -s localhost:5225/_cypher -H 'Content-Type: application/json' \
  -d '{"query": "MATCH (a:Account)-[:PAID]->(b:Account) RETURN a.owner, b.owner"}'
```

## Next steps

- [What is Clew](https://www.clewdb.com/docs/get-started/what-is-clew/)
- [Load data in bulk](https://www.clewdb.com/docs/guides/load-data/)
- [Search inside a query](https://www.clewdb.com/docs/guides/search-in-cypher/)
- [Clew for AI agents](https://www.clewdb.com/ai.html)

## Status

Clew is in preview. The newest release is a release candidate, so the APIs can still change
before the first stable release. Found a bug or have a question? [Open an issue](../../issues) with the output of
`clew --version`. For a security problem, see [SECURITY.md](SECURITY.md).

