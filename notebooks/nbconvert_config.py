# Settings I run the notebook with headless (see "How to run" in the README).
# They keep re-runs from changing the notebook when the results don't change.

# No per-cell run timestamps in the cell metadata.
c.ExecutePreprocessor.record_timing = False
# The full run rebuilds every table, so I give each cell plenty of time.
c.ExecutePreprocessor.timeout = 2400
# Merge back-to-back print chunks after the run. How the kernel splits printed
# text into chunks depends on timing, so without this the same output can be
# saved as a different number of chunks from one run to the next.
c.NotebookExporter.preprocessors = ["nbconvert.preprocessors.CoalesceStreamsPreprocessor"]
