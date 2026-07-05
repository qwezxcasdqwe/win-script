# win-script

Простой Windows-скрипт. Описание задачи — позже.

## Запуск

**PowerShell:**

```powershell
.\scripts\main.ps1
```

**CMD / двойной клик:**

```text
run.bat
```

или:

```text
scripts\main.bat
```

## Структура

```text
win-script/
├── run.bat           # точка входа (запускает PowerShell-скрипт)
├── scripts/
│   ├── main.bat      # вариант для cmd
│   └── main.ps1      # основной скрипт
└── README.md
```