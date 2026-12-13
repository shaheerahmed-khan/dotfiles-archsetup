---
name: gen-ai
description: "Use for generative AI tasks: LLMs, prompt engineering, RAG, diffusion models, fine-tuning. Trigger on 'generative AI', 'LLM', 'prompt engineering', 'RAG', 'retrieval augmented generation', 'diffusion', 'stable diffusion', 'fine-tune'."
---

# Generative AI

LLMs, prompt engineering, RAG pipelines, and generative model applications.

## LLM Fundamentals

```
Transformer → Attention mechanism → Next token prediction
Context window: max tokens the model can process
Temperature: 0 (deterministic) → 1+ (creative/chaotic)
Top-p: nucleus sampling, filters low-probability tokens
Tokenization: text → integer tokens → embeddings
```

## Prompt Engineering Patterns

### Zero-Shot
```
Classify the following text as positive, negative, or neutral:
"The product works fine but the shipping was slow."
```

### Few-Shot
```
Classify sentiment:
"I love this product!" → Positive
"Terrible experience." → Negative
"It's okay, nothing special." → Neutral
"The product works fine but the shipping was slow." →
```

### Chain-of-Thought
```
Solve step by step:
1. First, identify the knowns...
2. Then, apply the formula...
3. Finally, calculate the result...
```

### System + User Pattern
```
System: You are a senior code reviewer. Focus on security and performance.
Review this code and suggest improvements:
User: [code block]
```

### Structured Output
```
Extract the following from the text as JSON:
{
  "name": "string",
  "date": "YYYY-MM-DD",
  "entities": ["string"],
  "summary": "string"
}
```

## RAG Pipeline

```
Document → Chunk → Embed → Store → Query → Retrieve → Generate
                                  ↑
                          Vector DB (Chroma/Pinecone/Qdrant)
```

### Implementation
```python
from langchain_community.document_loaders import DirectoryLoader
from langchain.text_splitter import RecursiveCharacterTextSplitter
from langchain_community.vectorstores import Chroma
from langchain_ollama import OllamaEmbeddings, ChatOllama

# Load and chunk
loader = DirectoryLoader("./docs", glob="**/*.md")
docs = loader.load()
splitter = RecursiveCharacterTextSplitter(chunk_size=1000, chunk_overlap=200)
chunks = splitter.split_documents(docs)

# Embed and store
vectorstore = Chroma.from_documents(
    chunks,
    OllamaEmbeddings(model="nomic-embed-text"),
    persist_directory="./chroma_db"
)

# RAG query
retriever = vectorstore.as_retriever(search_kwargs={"k": 5})
llm = ChatOllama(model="qwen3.5:9b")

from langchain.chains import RetrievalQA
chain = RetrievalQA.from_chain_type(llm=llm, retriever=retriever)
result = chain.invoke("What is the main architecture?")
```

## Advanced RAG Techniques

| Technique | Purpose |
|-----------|---------|
| Hybrid search | Combine BM25 + semantic search |
| Re-ranking | Cross-encoder re-ranks retrieved docs |
| Self-RAG | Model decides when to retrieve |
| Corrective RAG | Validates retrieved content quality |
| Graph RAG | Knowledge graph + vector search |
| Multi-query RAG | Generates multiple query variations |

## Prompt Injection Defense

```
1. Input sanitization: strip control characters, limit length
2. System prompt isolation: separate instructions from user input
3. Output validation: check response against expected format
4. Sandboxing: execute untrusted code in isolated environment
5. Rate limiting: prevent abuse through volume
```

## Free Tools

| Tool | Purpose |
|------|---------|
| Ollama | Local LLM inference |
| LM Studio | GUI for local models |
| LangChain | RAG/agent framework |
| LlamaIndex | Data framework for LLMs |
| Chroma | Local vector database |
| Hugging Face | Models, datasets, spaces |
| OpenRouter | Multi-provider API gateway |

## Integration Points

| Pair With | For |
|-----------|-----|
| `agentic-ai` | Agent architectures with LLMs |
| `machine-learning` | Model training fundamentals |
| `api-design` | LLM API patterns |
| `security-audit` | Prompt injection defense |
