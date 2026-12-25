FROM mcr.microsoft.com/playwright/python:v1.49.1-noble
WORKDIR /tests
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY . .
ENV PYTHONPATH=/tests
# pylenium registers its own pytest plugin, which clashes with pytest-playwright's options
CMD ["sh", "-c", "pytest -v -p no:pylenium playwright selenium pylenium --junitxml=/results/tests.xml"]
