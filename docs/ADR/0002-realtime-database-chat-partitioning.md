# ADR 0002: Realtime Database Chat Message Partitioning

- **Status**: Accepted
- **Date**: 2026-07-20
- **Deciders**: Core Engineering Team

---

## Context & Problem Statement
Storing all historical chat messages under a flat root path `/chat_rooms/{roomId}/messages/{messageId}` in Firebase Realtime Database (RTDB) causes severe performance degradation over time:
1. Large chat rooms accumulate thousands of child nodes, increasing memory footprint and sync latency.
2. Querying recent messages requires downloading large tree segments.
3. Database backups and maintenance operations become slow.

---

## Decision Outcome
Chosen Option: **Monthly Message Partitioning (`YYYY_MM`)**.

Chat messages are written under monthly subkeys:
`/chat_rooms/{roomId}/messages/{YYYY_MM}/{messageId}`

Additionally, a scheduled Cloud Function (`cleanupOldChatPartitions`) runs monthly to archive or purge partitions older than 90 days.

---

## Consequences
- **Positive**: Sub-second chat synchronization, lower client memory usage, bounded node size.
- **Tradeoffs**: Loading historical messages across year/month boundaries requires fetching separate partition keys.
