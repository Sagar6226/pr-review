# LLM calls, RAG and agents

Apply only the sections the diff touches.

## Model calls

- No timeout, or no cap on output tokens.
- Retries stacked on the SDK's own retries, or retrying errors that cannot succeed.
- Model or deployment name, API version or temperature hardcoded where the project has a config for them.
- History, documents or tool results added to the request with no token limit.
- Truncated, filtered or refused responses treated as normal answers. Check the finish reason.
- One call per item in a loop where a batch or a single call would do.

## Prompts and output

- Untrusted text (user input, retrieved documents, tool results) placed in the system message or not marked off as data.
- Template variables that do not match the values passed in.
- Personal data or secrets sent to the model without need.
- Model output parsed with no schema check and no path for invalid output.
- Model output passed to SQL, a shell, HTML, a URL or a tool call without validation.

## Retrieval

- Search with no tenant or permission filter. In a multi-tenant service this is a BLOCKER.
- Embedding model, dimensions or chunking changed without a re-index, or different at query time and index time.
- No handling for empty or weak results, so the model answers from nothing.
- Citations that cannot be traced to the chunks retrieved.

## Agents, tools and MCP

- No limit on steps, recursion, time or spend.
- Tools that write, delete, send or pay with no approval step, or that run with the service's rights instead of the end user's.
- Tool arguments not validated. Tool failures returned to the model as success.
- Parallel graph branches writing the same state key with no reducer.
- Memory or checkpoints keyed without user and tenant, or kept in process memory in production.

## Evaluation and tracing

- A changed prompt, model, retrieval setting or tool description with no eval case, when the repository has an eval suite.
- Token usage, model and trace ID not recorded where the project tracks them.

Do not report: prompt wording you would phrase differently, non-determinism in itself, or the absence of a guardrail or eval framework the project never had.
