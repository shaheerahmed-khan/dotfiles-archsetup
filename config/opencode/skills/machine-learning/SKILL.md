---
name: machine-learning
description: "Use for ML tasks: model training, evaluation, deployment, data processing. Trigger on 'machine learning', 'ML', 'deep learning', 'neural network', 'TensorFlow', 'PyTorch', 'scikit-learn', 'training', 'model', 'MLOps'."
---

# Machine Learning

Classical ML, deep learning, data pipelines, and MLOps fundamentals.

## ML Workflow

```
Data → Preprocess → Feature Engineering → Train → Evaluate → Deploy → Monitor
  ↑                                                              ↓
  └──────────────────── Feedback Loop ──────────────────────────┘
```

## Classical ML (scikit-learn)

```python
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import classification_report, confusion_matrix
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler

# Pipeline (prevents data leakage)
pipeline = Pipeline([
    ('scaler', StandardScaler()),
    ('classifier', RandomForestClassifier(n_estimators=100, random_state=42))
])

# Split
X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)

# Train
pipeline.fit(X_train, y_train)

# Evaluate
y_pred = pipeline.predict(X_test)
print(classification_report(y_test, y_pred))
```

## Deep Learning (PyTorch)

```python
import torch
import torch.nn as nn
from torch.utils.data import DataLoader, TensorDataset

class NeuralNet(nn.Module):
    def __init__(self, input_dim, hidden_dim, output_dim):
        super().__init__()
        self.layers = nn.Sequential(
            nn.Linear(input_dim, hidden_dim),
            nn.ReLU(),
            nn.Dropout(0.2),
            nn.Linear(hidden_dim, hidden_dim),
            nn.ReLU(),
            nn.Dropout(0.2),
            nn.Linear(hidden_dim, output_dim)
        )

    def forward(self, x):
        return self.layers(x)

# Training loop
model = NeuralNet(784, 256, 10)
optimizer = torch.optim.Adam(model.parameters(), lr=1e-3)
criterion = nn.CrossEntropyLoss()

for epoch in range(10):
    model.train()
    for batch_x, batch_y in train_loader:
        optimizer.zero_grad()
        output = model(batch_x)
        loss = criterion(output, batch_y)
        loss.backward()
        optimizer.step()

    # Validate
    model.eval()
    with torch.no_grad():
        correct = sum(model(x).argmax(1) == y for x, y in val_loader)
```

## Data Processing

```python
import pandas as pd
import numpy as np

# Handle missing values
df.fillna(df.median(numeric_only=True), inplace=True)

# Feature encoding
from sklearn.preprocessing import LabelEncoder, OneHotEncoder

# Categorical → numeric
le = LabelEncoder()
df['category_encoded'] = le.fit_transform(df['category'])

# Feature scaling
from sklearn.preprocessing import StandardScaler, MinMaxScaler

scaler = StandardScaler()  # z-score: (x - mean) / std
df_scaled = scaler.fit_transform(df[numeric_cols])

# Feature selection
from sklearn.feature_selection import SelectKBest, f_classif

selector = SelectKBest(f_classif, k=10)
X_selected = selector.fit_transform(X, y)
```

## Model Evaluation

| Metric | Use Case | Range |
|--------|----------|-------|
| Accuracy | Balanced classification | 0-1 (higher better) |
| Precision | Minimize false positives | 0-1 |
| Recall | Minimize false negatives | 0-1 |
| F1 Score | Balance precision/recall | 0-1 |
| AUC-ROC | Binary classification | 0-1 |
| MSE | Regression | 0-∞ (lower better) |
| R² | Regression fit quality | 0-1 |

## MLOps

```
Version Control:  DVC (data), Git (code)
Experiment Track: MLflow, Weights & Biases
Model Registry:  MLflow Model Registry
Serving:         FastAPI, BentoML, TorchServe
Monitoring:      Evidently AI, Prometheus
```

## Free Resources

| Resource | Type |
|----------|------|
| scikit-learn docs | Classical ML reference |
| fast.ai | Deep learning course (free) |
| Kaggle | Datasets, notebooks, competitions |
| Papers With Code | Research + implementations |
| Hugging Face | Pre-trained models, datasets |
| Google Colab | Free GPU for training |
| MLflow | Experiment tracking (open source) |

## Integration Points

| Pair With | For |
|-----------|-----|
| `gen-ai` | LLM fundamentals |
| `agentic-ai` | ML-powered agents |
| `python-best-practices` | Python ML code |
| `db-schema` | Feature store design |
