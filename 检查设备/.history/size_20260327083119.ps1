# $TotalSize = (Get-CimInstance -ClassName Win32_DiskDrive | Measure-Object -Property Size -Sum).Sum
# Write-Host "总硬盘容量: $([math]::Round($TotalSize / 1GB, 2)) GB"

$memory = Get-CimInstance Win32_PhysicalMemory | Select-Object Manufacturer, PartNumber, Capacity, Speed, SerialNumber | Format-Table -AutoSize
Write-Host "123: $memory"
