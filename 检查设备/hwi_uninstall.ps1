$RegPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$AppName = "computer_info_66"     # ← 必须和你之前设置的自启动名字完全一致！

Write-Host "正在删除开机启动项..." -ForegroundColor Yellow

if (Get-ItemProperty -Path $RegPath -Name $AppName -ErrorAction SilentlyContinue) {
    Remove-ItemProperty -Path $RegPath -Name $AppName -Force
    Write-Host "✅ 开机启动已成功删除！" -ForegroundColor Green
    
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show(
        "✅ 已彻底删除开机启动！`n`n这个工具以后不会再自动运行了。", 
        "操作成功", "OK", "Information"
    ) | Out-Null
} else {
    Write-Host "⚠️ 没有找到该启动项，可能已经删除过了。" -ForegroundColor Yellow
    [System.Windows.Forms.MessageBox]::Show("没有找到启动项，可能已经删除过了。", "提示", "OK", "Information") | Out-Null
}