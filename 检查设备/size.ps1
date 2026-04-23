# 获取硬盘信息并拼接字符串
$disks = (Get-CimInstance Win32_DiskDrive | ForEach-Object {
    # 获取原始字节大小
    $sizeBytes = $_.Size
    
    # 自动判断单位 (GB 或 TB) 以便阅读
    if ($sizeBytes -gt 2TB) {
        $sizeFormatted = [Math]::Round($sizeBytes / 1TB, 1)
        $unit = "TB"
    } else {
        $sizeFormatted = [Math]::Round($sizeBytes / 1GB, 0)
        $unit = "GB"
    }
    
    # 拼接：型号 容量
    "$($_.Model.Trim()) ${sizeFormatted}${unit}"
}) -join " | "

# 输出结果
Write-Host "硬盘信息: $disks"