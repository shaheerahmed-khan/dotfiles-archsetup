---
name: agentic-ai
description: "Use for building AI agents, tool-using systems, and autonomous workflows. Trigger on 'agent', 'agentic', 'ReAct', 'tool use', 'function calling', 'LangGraph', 'CrewAI', 'autonomous agent', 'multi-agent'."
---

# Agentic AI

Building autonomous AI agents with tool use, planning, memory, and multi-agent coordination.

## Core Concepts

```
Agent Loop:    Observe → Think → Act → Observe → ...
Pattern:       ReAct (Reasoning + Acting)
Memory:        Short-term (context) / Long-term (vector store) / Working (scratchpad)
Tools:         Functions the agent can call (APIs, code execution, web search, file system)
Planning:      ReAct / Chain-of-Thought / Tree-of-Thought / Reflection
```

## Agent Architectures

### Simple ReAct Agent
```python
from langgraph.prebuilt import create_react_agent
from langchain_ollama import ChatOllama

llm = ChatOllama(model="qwen3.5:9b", base_url="http://localhost:11434")

tools = [web_search, code_executor, file_reader]

agent = create_react_agent(llm, tools)

result = agent.invoke({
    "messages": [("user", "Research the latest React patterns and write a summary")]
})
```

### Multi-Agent System (CrewAI)
```python
from crewai import Agent, Task, Crew

researcher = Agent(
    role="Research Analyst",
    goal="Find comprehensive information about the given topic",
    tools=[web_search, pdf_reader],
    llm="ollama/qwen3.5:9b"
)

writer = Agent(
    role="Content Writer",
    goal="Write engaging, well-structured content",
    tools=[file_writer],
    llm="ollama/qwen3.5:9b"
)

research_task = Task(
    description="Research React Server Components",
    agent=researcher,
    expected_output="Detailed research report"
)

writing_task = Task(
    description="Write a blog post from the research",
    agent=writer,
    expected_output="Published blog post"
)

crew = Crew(agents=[researcher, writer], tasks=[research_task, writing_task])
crew.kickoff()
```

### LangGraph State Machine
```python
from langgraph.graph import StateGraph, MessagesState
from langgraph.prebuilt import ToolNode

def agent_node(state: MessagesState):
    response = llm.bind_tools(tools).invoke(state["messages"])
    return {"messages": [response]}

def should_continue(state: MessagesState):
    last = state["messages"][-1]
    return "tools" if last.tool_calls else "__end__"

graph = StateGraph(MessagesState)
graph.add_node("agent", agent_node)
graph.add_node("tools", ToolNode(tools))
graph.add_edge("agent", "tools")
graph.add_conditional_edges("agent", should_continue)
graph.set_entry_point("agent")

app = graph.compile()
```

## Tool Design Patterns

```python
from langchain_core.tools import tool

@tool
def search_web(query: str) -> str:
    """Search the web for current information about a topic."""
    # Implementation
    return results

@tool
def execute_code(code: str) -> str:
    """Execute Python code in a sandboxed environment."""
    # Sandboxed execution
    return output

# Tool naming: verb_noun, snake_case, descriptive
# Always include docstring (becomes tool description for LLM)
# Keep parameters minimal and typed
```

## Memory Systems

```python
# Short-term: conversation buffer
from langchain.memory import ConversationBufferWindowMemory

# Long-term: vector store
from langchain_community.vectorstores import Chroma
from langchain_ollama import OllamaEmbeddings

vectorstore = Chroma(
    collection="agent_memory",
    embedding_function=OllamaEmbeddings(model="nomic-embed-text")
)

# Working memory: scratchpad for current task
class AgentState:
    task: str
    plan: list[str]
    observations: list[str]
    reflections: list[str]
```

## Free Frameworks

| Framework | Use Case | Local? |
|-----------|----------|--------|
| LangGraph | Complex agent workflows | Yes |
| CrewAI | Multi-agent role-based | Yes |
| AutoGen | Multi-agent conversation | Yes |
| smolagents | Lightweight tool agents | Yes |
| Pydantic AI | Type-safe agents | Yes |
| OpenAI Swarm | Agent handoffs | Yes |

## Free Inference

- **Ollama**: Local models (qwen3.5:9b, phi4-mini, gemma4:e2b)
- **Groq**: Free API tier (fast inference)
- **Together.ai**: Free credits
- **OpenRouter**: Free models available
- **Hugging Face**: Free inference API

## Project Ideas

1. **Beginner**: Tool-calling agent that searches + summarizes
2. **Intermediate**: Multi-agent research team with memory
3. **Advanced**: Self-improving coding agent with reflection loop

## Integration Points

| Pair With | For |
|-----------|-----|
| `gen-ai` | LLM fundamentals, prompt engineering |
| `machine-learning` | Model training, fine-tuning |
| `api-design` | Tool API design patterns |
| `test-strategy` | Agent evaluation, benchmarks |
