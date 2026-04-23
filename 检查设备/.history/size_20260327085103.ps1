# 获取所有内存信息
$memModules = Get-CimInstance Win32_PhysicalMemory

# 构建字符串列表
# 逻辑：遍历每一条内存 -> 拼接"制造商 型号" -> 用逗号连接所有结果
$memoryString = ($memModules | ForEach-Object {
    "$($_.Manufacturer.Trim()) $($_.PartNumber.Trim())"
}) -join ", "

# 输出结果
Write-Host "拼接结果: $memoryString"