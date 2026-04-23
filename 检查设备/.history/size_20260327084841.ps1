$memModules = Get-CimInstance Win32_PhysicalMemory

Write-Host "检测到 $($memModules.Count) 条内存，详情如下：" -ForegroundColor Cyan

foreach ($mem in $memModules) {
    # 1. 拼接制造商和型号 (中间用空格分开)
    # .Trim() 用于去除可能存在的首尾空格
    $brandModelString = "$($mem.Manufacturer.Trim()) $($mem.PartNumber.Trim())"
    
    # 2. 计算容量
    $capacityGB = [Math]::Round($mem.Capacity / 1GB, 0)

    # 3. 输出结果
    Write-Host "插槽 $($mem.DeviceLocator): [$brandModelString] - ${capacityGB}GB"
}