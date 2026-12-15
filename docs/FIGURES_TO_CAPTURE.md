# Terminal Figures to Capture Manually (Figures 6.2 – 6.6)

Run each command below in Windows PowerShell from the repository root (`d:\programming\laragon\www\event-smart`), capture a clean screenshot of the terminal output, and insert it into the corresponding `[INSERT FIGURE 6.x HERE]` placeholder in `docs/CHAPTER_6_final_v2.docx`.

---

## Figure 6.2 — Core Backend and Web Frontend Unit Test Execution Results

```powershell
cd backend; npm test
cd ..\frontend; npx vitest run
cd ..
```

---

## Figure 6.3 — AI Microservice Unit Test Execution Results (`pytest`)

```powershell
cd ai-service; .\.venv\Scripts\python.exe -m pytest -q
cd ..
```

---

## Figure 6.4 — Android Mobile Application Test Execution Results (`flutter test`)

```powershell
cd mobile; flutter test --no-pub
cd ..
```

---

## Figure 6.5 — Backend Integration and API Contract Verification Output

```powershell
cd backend
$scripts = @(
  "verify:events",
  "verify:bookings",
  "verify:checkin",
  "verify:vendors",
  "verify:marketplace",
  "verify:disputes",
  "verify:admin",
  "verify:security",
  "verify:dashboards",
  "verify:notifications",
  "verify:compat",
  "verify:ai",
  "api:breaking"
)
foreach ($s in $scripts) {
  npm run $s | Out-Null
  if ($LASTEXITCODE -eq 0) {
    Write-Host "PASS  $s" -ForegroundColor Green
  } else {
    Write-Host "FAIL  $s (exit $LASTEXITCODE)" -ForegroundColor Red
  }
}
cd ..
```

---

## Figure 6.6 — Multi-Service Integration Smoke Verification (`Invoke-RestMethod`)

Ensure MySQL, `backend` (`http://localhost:5000`), and `ai-service` (`http://localhost:8000`) are running, then execute:

```powershell
Invoke-RestMethod http://localhost:5000/api/v1/health | ConvertTo-Json -Depth 4
Invoke-RestMethod http://localhost:8000/internal/v1/health | ConvertTo-Json -Depth 4
Invoke-RestMethod http://localhost:5000/api/v1/events | ConvertTo-Json -Depth 4
Invoke-RestMethod -Method Post -Uri http://localhost:5000/api/v1/ai/chat -ContentType "application/json; charset=utf-8" -Body '{"message":"عايز ورش عمل تك في القاهرة بميزانية أقل من 500 جنيه"}' | ConvertTo-Json -Depth 5
```
