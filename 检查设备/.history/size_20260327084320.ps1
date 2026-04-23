# $TotalSize = (Get-CimInstance -ClassName Win32_DiskDrive | Measure-Object -Property Size -Sum).Sum
# Write-Host "总硬盘容量: $([math]::Round($TotalSize / 1GB, 2)) GB"
$memModules = Get-CimInstance Win32_PhysicalMemory

# 计算总容量
$totalCapacity = [Math]::Round(($memModules | Measure-Object -Property Capacity -Sum).Sum / 1GB, 0)

# 获取单条信息（假设所有内存频率和容量一致，取第一条做参考）
$firstModule = $memModules | Select-Object -First 1
$capacityPerStick = [Math]::Round($firstModule.Capacity / 1GB, 0)
$speed = $firstModule.Speed
$manufacturer = $firstModule.Manufacturer

# 计算插槽数量
$stickCount = ($memModules | Measure-Object).Count

Write-Host "1111: $totalCapacity GB"
Write-Host "2222: $stickCount x ${capacityPerStick}GB ($speed MHz) - $manufacturer"

$totalMemory = "$(([Math]::Round((Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB, 0))) GB"
Write-Host "总硬盘容量: $totalMemory"