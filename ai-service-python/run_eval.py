import json
import requests
import time
import csv

API_URL = "http://127.0.0.1:8001/nl-to-sql"

with open("eval_questions.json") as f:
    questions = json.load(f)

results = []

success_count = 0
total_latency = 0

for q in questions:
    start = time.time()

    try:
        r = requests.post(API_URL, json={"question": q["question"]})
        latency = int((time.time() - start) * 1000)

        if r.status_code == 200:
            data = r.json()
            sql = data.get("sql", "")
            success = True
            success_count += 1
        else:
            sql = ""
            success = False

    except Exception:
        latency = 0
        sql = ""
        success = False

    total_latency += latency

    results.append({
        "question": q["question"],
        "success": success,
        "latency_ms": latency,
        "sql": sql
    })

# Save CSV
with open("eval_results.csv", "w") as f:
    writer = csv.DictWriter(f, fieldnames=results[0].keys())
    writer.writeheader()
    writer.writerows(results)

# Metrics
total = len(results)
avg_latency = total_latency / total if total else 0
success_rate = (success_count / total) * 100 if total else 0

print("----- Evaluation Summary -----")
print(f"Total Questions: {total}")
print(f"Success Rate: {success_rate:.2f}%")
print(f"Average Latency: {avg_latency:.2f} ms")
print("Results saved to eval_results.csv")