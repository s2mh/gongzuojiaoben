# 获取所有物理内存条信息
$memModules = Get-CimInstance Win32_PhysicalMemory

# 1. 计算总容量
$totalCapacity = [Math]::Round(($memModules | Measure-Object -Property Capacity -Sum).Sum / 1GB, 0)
Write-Host "================ 内存概览 ================" -ForegroundColor Cyan
Write-Host "总插槽数: $($memModules.Count)"
Write-Host "总物理内存: $totalCapacity GB"
Write-Host "==========================================" -ForegroundColor Cyan

# 2. 循环输出每一条内存的详细信息
Write-Host "`n详细列表:"
foreach ($mem in $memModules) {
    # 将容量换算为 GB
    $capacityGB = [Math]::Round($mem.Capacity / 1GB, 0)
    
    # 格式化制造商（去除可能存在的空格）
    $manufacturer = $mem.Manufacturer.Trim()
    
    # 格式化部件号/型号
    $partNumber = $mem.PartNumber.Trim()

    Write-Host "`n- 内存条 $($mem.DeviceLocator)" -ForegroundColor Yellow
    Write-Host "  制造商:     $manufacturer"
    Write-Host "  容量:       ${capacityGB} GB"
    Write-Host "  频率:       $($mem.Speed) MHz"
    Write-Host "  型号:       $partNumber"
    Write-Host "  序列号:     $($mem.SerialNumber.Trim())"
    Write-Host "  带宽:       $($mem.ConfiguredClockSpeed) MHz (基础频率)"
}