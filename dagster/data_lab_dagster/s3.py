"""The Hugging Face S3 buckets every pipeline reads and writes (DATALAB_S3_*), through boto3."""

import os

import boto3
from botocore.config import Config
from botocore.exceptions import ClientError


def raw_bucket() -> str:
    return os.environ.get("DATALAB_S3_RAW_BUCKET", "data-lab-raw")


def curated_bucket() -> str:
    return os.environ.get("DATALAB_S3_CURATED_BUCKET", "data-lab-curated")


def s3_client(**config):
    """boto3 for the buckets; `config` adds to its botocore Config (generate() waits longer on large uploads)."""
    return boto3.client(
        "s3",
        endpoint_url=os.environ["DATALAB_S3_ENDPOINT"],
        region_name=os.environ.get("DATALAB_S3_REGION", "us-east-1"),
        aws_access_key_id=os.environ["DATALAB_S3_ACCESS_KEY"],
        aws_secret_access_key=os.environ["DATALAB_S3_SECRET_ACCESS_KEY"],
        # The HF S3 API wants path-style URLs and rejects newer boto3 checksum defaults.
        config=Config(
            s3={"addressing_style": "path"},
            request_checksum_calculation="when_required",
            response_checksum_validation="when_required",
            **config,
        ),
    )


def head(s3, bucket: str, key: str) -> dict | None:
    try:
        return s3.head_object(Bucket=bucket, Key=key)
    except ClientError as e:
        if e.response["Error"]["Code"] in ("404", "NoSuchKey", "NotFound"):
            return None
        raise
