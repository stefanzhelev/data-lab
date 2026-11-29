terraform {
  required_version = ">= 1.0"
  required_providers {
    kafka = {
      source  = "Mongey/kafka"
      version = "~> 0.13"
    }
  }
  backend "kubernetes" {
    secret_suffix = "redpanda-topic"
    namespace     = "flux-system"
  }
}

# The broker is plaintext / no-SASL on an internal ClusterIP (see
# flux-apps/redpanda/redpanda-broker/helmrelease.yaml), so the provider needs no
# credentials — it talks the Kafka admin API to the in-cluster bootstrap address. The
# tofu-controller runner reaches this over ClusterIP exactly as stocks-database reaches
# ClickHouse. The internal Kafka listener is port 9093 (NOT 9092) — confirmed against the
# chart's rendered Service.
provider "kafka" {
  bootstrap_servers = ["redpanda.redpanda.svc.cluster.local:9093"]
  tls_enabled       = false
  # SASL omitted -> plaintext
}

# The stocks intraday minute-aggregate topic. The producer (stocks repo, separate) keys each
# message by ticker for per-ticker ordering; ClickHouse's Kafka engine consumes it (see
# flux-apps/clickhouse/clickhouse-kafka-sink). RF=1 matches the single broker.
#
# Retention is 8 days: covers the ~1.5-day window before massive's durable CSV flatfile
# lands plus a full trading week. retention.bytes is a ~10Gi backstop so a runaway producer
# can't fill the 20Gi PVC. cleanup.policy=delete (a buffer, not a compacted log).
resource "kafka_topic" "minute_agg" {
  name               = "stocks.minute.agg"
  partitions         = 6
  replication_factor = 1
  config = {
    "retention.ms"    = "691200000" # 8 days
    "cleanup.policy"  = "delete"
    "retention.bytes" = "10737418240" # ~10Gi
  }
}

# The IBKR live-signal minute-aggregate topic — sibling of stocks.minute.agg, fed by
# producer-ibkr (IB Gateway scanner). Same per-ticker keying; a parallel ClickHouse
# Kafka chain (minute_agg_ibkr) consumes it. Far smaller feed (<=50 watch-listed names
# vs the whole market), so fewer partitions and a smaller byte backstop; retention
# matches massive (8 days) so the two feeds line up for comparison. RF=1 (single broker).
resource "kafka_topic" "minute_ibkr" {
  name               = "stocks.minute.ibkr"
  partitions         = 3
  replication_factor = 1
  config = {
    "retention.ms"    = "691200000" # 8 days
    "cleanup.policy"  = "delete"
    "retention.bytes" = "2147483648" # ~2Gi
  }
}
