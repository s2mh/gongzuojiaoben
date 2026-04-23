# 启动新的 PowerShell 进程在后台运行
Start-Process PowerShell.exe -ArgumentList @"
    -NoProfile -ExecutionPolicy Bypass -File "D:\hh.ps1"
"@ -WindowStyle Hidden