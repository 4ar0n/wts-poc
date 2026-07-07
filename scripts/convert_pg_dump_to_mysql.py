#!/usr/bin/env python3
"""Extract wts-poc chat_* tables from a PostgreSQL pg_dump and emit MySQL SQL."""

from __future__ import annotations

import argparse
import re
from pathlib import Path

CHAT_TABLES = [
    "chat_customer",
    "chat_conversation",
    "chat_message",
    "chat_audit_event",
    "chat_judgement",
    "chat_token_usage",
]

MYSQL_SCHEMA = {
    "chat_customer": """
CREATE TABLE IF NOT EXISTS chat_customer (
    id CHAR(36) NOT NULL PRIMARY KEY,
    phone_number VARCHAR(64) NOT NULL,
    whatsapp_name VARCHAR(255) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    UNIQUE KEY chat_customer_phone_number_key (phone_number),
    KEY idx_chat_customer_phone (phone_number),
    KEY idx_chat_customer_name (whatsapp_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
""",
    "chat_conversation": """
CREATE TABLE IF NOT EXISTS chat_conversation (
    id CHAR(36) NOT NULL PRIMARY KEY,
    customer_id CHAR(36) NOT NULL,
    started_at DATETIME(6) NOT NULL,
    last_message_at DATETIME(6) NOT NULL,
    KEY idx_chat_conversation_customer (customer_id),
    CONSTRAINT chat_conversation_customer_id_fkey
        FOREIGN KEY (customer_id) REFERENCES chat_customer(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
""",
    "chat_message": """
CREATE TABLE IF NOT EXISTS chat_message (
    id CHAR(36) NOT NULL PRIMARY KEY,
    conversation_id CHAR(36) NOT NULL,
    sender VARCHAR(32) NOT NULL,
    message_text TEXT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_chat_message_conversation_time (conversation_id, created_at),
    CONSTRAINT chat_message_conversation_id_fkey
        FOREIGN KEY (conversation_id) REFERENCES chat_conversation(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
""",
    "chat_audit_event": """
CREATE TABLE IF NOT EXISTS chat_audit_event (
    id CHAR(36) NOT NULL PRIMARY KEY,
    conversation_id CHAR(36) NOT NULL,
    user_message_id CHAR(36) NULL,
    bot_message_id CHAR(36) NULL,
    contacts JSON NOT NULL,
    status VARCHAR(32) NOT NULL,
    error_message TEXT NOT NULL,
    latency_ms INT UNSIGNED NOT NULL DEFAULT 0,
    deepseek_metadata JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_chat_audit_conversation_time (conversation_id, created_at),
    CONSTRAINT chat_audit_event_conversation_id_fkey
        FOREIGN KEY (conversation_id) REFERENCES chat_conversation(id) ON DELETE CASCADE,
    CONSTRAINT chat_audit_event_user_message_id_fkey
        FOREIGN KEY (user_message_id) REFERENCES chat_message(id) ON DELETE SET NULL,
    CONSTRAINT chat_audit_event_bot_message_id_fkey
        FOREIGN KEY (bot_message_id) REFERENCES chat_message(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
""",
    "chat_judgement": """
CREATE TABLE IF NOT EXISTS chat_judgement (
    id CHAR(36) NOT NULL PRIMARY KEY,
    audit_event_id CHAR(36) NOT NULL,
    user_feedback_message_id CHAR(36) NULL,
    classification VARCHAR(32) NOT NULL,
    reason TEXT NOT NULL,
    raw_response JSON NOT NULL,
    email_sent TINYINT(1) NOT NULL DEFAULT 0,
    email_error TEXT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_chat_judgement_classification (classification),
    KEY idx_chat_judgement_created_at (created_at),
    CONSTRAINT chat_judgement_audit_event_id_fkey
        FOREIGN KEY (audit_event_id) REFERENCES chat_audit_event(id) ON DELETE CASCADE,
    CONSTRAINT chat_judgement_user_feedback_message_id_fkey
        FOREIGN KEY (user_feedback_message_id) REFERENCES chat_message(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
""",
    "chat_token_usage": """
CREATE TABLE IF NOT EXISTS chat_token_usage (
    id CHAR(36) NOT NULL PRIMARY KEY,
    conversation_id CHAR(36) NULL,
    audit_event_id CHAR(36) NULL,
    judgement_id CHAR(36) NULL,
    provider VARCHAR(64) NOT NULL DEFAULT 'deepseek',
    model VARCHAR(128) NOT NULL,
    feature_name VARCHAR(32) NOT NULL,
    prompt_tokens INT UNSIGNED NOT NULL DEFAULT 0,
    completion_tokens INT UNSIGNED NOT NULL DEFAULT 0,
    total_tokens INT UNSIGNED NOT NULL DEFAULT 0,
    estimated_cost_usd DECIMAL(12,8) NULL,
    raw_usage JSON NOT NULL,
    created_at DATETIME(6) NOT NULL,
    KEY idx_chat_token_usage_created_at (created_at),
    KEY idx_chat_token_usage_feature (feature_name),
    CONSTRAINT chat_token_usage_conversation_id_fkey
        FOREIGN KEY (conversation_id) REFERENCES chat_conversation(id) ON DELETE CASCADE,
    CONSTRAINT chat_token_usage_audit_event_id_fkey
        FOREIGN KEY (audit_event_id) REFERENCES chat_audit_event(id) ON DELETE CASCADE,
    CONSTRAINT chat_token_usage_judgement_id_fkey
        FOREIGN KEY (judgement_id) REFERENCES chat_judgement(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
""",
}


def sql_literal(value: str | None) -> str:
    if value is None or value == r"\N":
        return "NULL"
    return "'" + value.replace("\\", "\\\\").replace("'", "''") + "'"


def normalize_timestamp(value: str) -> str:
    if value in (r"\N", ""):
        return value
    return value.replace("T", " ").replace("+00", "")


def parse_copy_blocks(path: Path) -> dict[str, list[list[str | None]]]:
    lines = path.read_text(encoding="utf-8").splitlines()
    blocks: dict[str, list[list[str | None]]] = {}
    current_table: str | None = None
    current_columns: list[str] = []

    copy_re = re.compile(
        r"^COPY public\.(" + "|".join(CHAT_TABLES) + r") \((.+)\) FROM stdin;$"
    )

    for line in lines:
        match = copy_re.match(line)
        if match:
            current_table = match.group(1)
            current_columns = [part.strip() for part in match.group(2).split(",")]
            blocks[current_table] = {"columns": current_columns, "rows": []}
            continue

        if current_table and line == r"\.":
            current_table = None
            current_columns = []
            continue

        if not current_table:
            continue

        parts = line.split("\t")
        row = [None if part == r"\N" else part for part in parts]
        blocks[current_table]["rows"].append(row)

    return blocks


def emit_inserts(table: str, block: dict) -> list[str]:
    statements = []
    columns = ", ".join(f"`{name}`" for name in block["columns"])
    for row in block["rows"]:
        values = []
        for column, value in zip(block["columns"], row):
            if value is None:
                values.append("NULL")
            elif column.endswith("_at"):
                values.append(sql_literal(normalize_timestamp(value)))
            elif column in {"email_sent"}:
                values.append("1" if value in {"t", "true", "True", "1"} else "0")
            else:
                values.append(sql_literal(value))
        statements.append(
            f"INSERT INTO `{table}` ({columns}) VALUES ({', '.join(values)});"
        )
    return statements


def convert(input_path: Path, output_path: Path) -> dict[str, int]:
    blocks = parse_copy_blocks(input_path)
    output_lines = [
        "SET NAMES utf8mb4;",
        "SET FOREIGN_KEY_CHECKS = 0;",
        "SET UNIQUE_CHECKS = 0;",
    ]

    drop_order = list(reversed(CHAT_TABLES))
    for table in drop_order:
        output_lines.append(f"DROP TABLE IF EXISTS `{table}`;")

    for table in CHAT_TABLES:
        output_lines.append(MYSQL_SCHEMA[table].strip())
        output_lines.append("")

    counts: dict[str, int] = {}
    for table in CHAT_TABLES:
        block = blocks.get(table, {"columns": [], "rows": []})
        inserts = emit_inserts(table, block)
        counts[table] = len(inserts)
        output_lines.extend(inserts)
        output_lines.append("")

    output_lines.extend(
        [
            "SET FOREIGN_KEY_CHECKS = 1;",
            "SET UNIQUE_CHECKS = 1;",
        ]
    )
    output_path.write_text("\n".join(output_lines) + "\n", encoding="utf-8")
    return counts


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("input", type=Path)
    parser.add_argument("-o", "--output", type=Path, required=True)
    args = parser.parse_args()
    counts = convert(args.input, args.output)
    print(f"Wrote {args.output}")
    for table, count in counts.items():
        print(f"  {table}: {count} rows")


if __name__ == "__main__":
    main()
