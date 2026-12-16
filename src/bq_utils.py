"""Helpers for running the project's SQL files against BigQuery.

Every query in this project lives in a numbered .sql file under sql/.
run_sql_file() dry-runs the file first so I can see what it will scan
before paying for it, then runs it and returns the result as a DataFrame.
"""

from __future__ import annotations

from pathlib import Path

import pandas as pd
from google.cloud import bigquery


def _fmt_bytes(n: int) -> str:
    # The BigQuery console's "MB" is really MiB (2**20), so I show that to match it.
    return f"{n:,} bytes ({n / 2**20:,.2f} MiB)"


def dry_run_bytes(client: bigquery.Client, sql_path: str | Path) -> int:
    """Dry-run a .sql file and return the bytes it would process, without running it.

    I use this for cost comparisons, where running the expensive side would
    defeat the point.
    """
    sql_path = Path(sql_path)
    # Cache off so the estimate reflects a real scan.
    cfg = bigquery.QueryJobConfig(dry_run=True, use_query_cache=False)
    n = client.query(sql_path.read_text(), job_config=cfg).total_bytes_processed or 0
    print(f"[{sql_path.name}] dry run only: {_fmt_bytes(n)} processed")
    return n


def run_sql_file(
    client: bigquery.Client,
    sql_path: str | Path,
    max_bytes: int | None = None,
) -> tuple[pd.DataFrame, int]:
    """Dry-run a .sql file, print the bytes it will process, then run it.

    Args:
        client: An authenticated BigQuery client.
        sql_path: Path to the .sql file to run.
        max_bytes: Optional safety cap. If the dry run says the query would
            scan more than this, I stop before running it.

    Returns:
        (result DataFrame, bytes processed according to the dry run)
    """
    sql_path = Path(sql_path)
    sql = sql_path.read_text()

    # Dry run first: it's free and tells me the scan size before I commit to it.
    # I turn the cache off so the estimate reflects a real scan.
    dry_cfg = bigquery.QueryJobConfig(dry_run=True, use_query_cache=False)
    dry_job = client.query(sql, job_config=dry_cfg)
    est_bytes = dry_job.total_bytes_processed or 0
    print(f"[{sql_path.name}] dry run: {_fmt_bytes(est_bytes)} processed")

    if max_bytes is not None and est_bytes > max_bytes:
        raise RuntimeError(
            f"{sql_path.name} would scan {_fmt_bytes(est_bytes)}, over the cap of {_fmt_bytes(max_bytes)}"
        )

    # The real run. The bytes I report are the dry run's processed bytes above.
    # The real run's billed and processed bytes can both change between
    # identical runs (billing rounds up per table, and on my clustered tables,
    # which I rebuild each run, the bytes skipped depend on how the rows were
    # stored), so printing them would change the notebook when nothing else did.
    job = client.query(sql)
    # My results are small aggregates, so the plain REST download is enough;
    # I skip the Storage API so it doesn't need an extra package or warn about it.
    df = job.result().to_dataframe(create_bqstorage_client=False)
    print(f"[{sql_path.name}] ran: {len(df):,} rows"
          f"{' (served from cache)' if job.cache_hit else ''}")
    return df, est_bytes
