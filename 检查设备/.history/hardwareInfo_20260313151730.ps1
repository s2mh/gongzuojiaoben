
function Send-Sms {
    param(
        [string]$PhoneNumber = "13800000000",
        [string]$SignName = "简效软件"
    )

    $uri = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/universalDBOperation"

    # --- 硬件采集部分 (修正了你报错的几行) ---
    
    # 1. 获取硬盘型号 (修正 join 逻辑)
    $diskList = Get-CimInstance Win32_DiskDrive | Select-Object -ExpandProperty Model
    $disks = $diskList -join " | "

    # 2. 获取内存容量 (修正了复杂的 $() 嵌套和 GB 标记)
    $memSizeRaw = (Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum
    $totalMemory = "$([Math]::Round($memSizeRaw / 1GB, 0)) GB"

    # 3. 获取 MAC 地址 (修正了末尾奇怪的符号)
    $mac = (Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }).MACAddress -join " | "

    # ---------------------------------------

    $payload = @{
        collection = "hardware_info"
        operation  = "add"
        data       = @{
            signName    = $SignName
            phoneNumber = $PhoneNumber
            disks       = $disks
            memory      = $totalMemory
            macAddress  = $mac
        }
    }

    $jsonBody = $payload | ConvertTo-Json -Depth 10 -Compress
    $utf8Bytes = [System.Text.Encoding]::UTF8.GetBytes($jsonBody)

    try {
        $response = Invoke-RestMethod -Uri $uri -Method Post -Body $utf8Bytes -ContentType "application/json; charset=utf-8"
        return $response
    } catch {
        Write-Error "发送失败: $_"
    }
} # 确保这里有闭合的大括号

# 执行
Send-Sms
return

# # 1. 获取显卡详细信息
# $gpu = Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, @{Name="VRAM_GB"; Expression={[Math]::Round($_.AdapterRAM / 1GB, 2)}}


# # 2. 获取硬盘列表
# $disks = (Get-CimInstance Win32_DiskDrive).Model -join " | "

# # 3. 获取内存总容量
# $totalMemory = "$(([Math]::Round((Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB, 0))) GB"

# # 4. 获取第一个物理网卡的 MAC 地址 (过滤掉虚拟和未连接的)
# $mac = (Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }).MACAddress -join " / "

# # 5. 构建最终对象
# $systemInfo = [PSCustomObject]@{
#     # 将显卡信息按照 {名称, 驱动, 显存} 格式拼接
#     GraphicsCard = "{0}, (Driver: {1}), {2}GB" -f $gpu[0].Name, $gpu[0].DriverVersion, $gpu[0].VRAM_GB
#     Memory       = $totalMemory
#     DiskModels   = $disks
#     MACAddress   = $mac
# }

# # 打印结果
# $systemInfo | Format-List

# # 1. 获取硬件原始 ID
# $uuid = (Get-CimInstance Win32_ComputerSystemProduct).UUID
# $cpuId = (Get-CimInstance Win32_Processor).ProcessorId

# # 2. 数据清洗：去除空格并转为大写，确保计算哈希前字符串的一致性
# $rawString = ("{0}{1}" -f $uuid, $cpuId).Replace(" ", "").ToUpper()

# # 3. 创建 MD5 哈希对象
# $md5 = [System.Security.Cryptography.MD5]::Create()

# # 4. 计算哈希值
# $stringBytes = [System.Text.Encoding]::UTF8.GetBytes($rawString)
# $hashBytes = $md5.ComputeHash($stringBytes)

# # 5. 将字节数组转换为 32 位十六进制字符串
# $machineCode = ($hashBytes | ForEach-Object { $_.ToString("x2") }) -join ""

# # 6. 友好输出
# Write-Host "------------------------------------"
# Write-Host "硬件原始信息:" -ForegroundColor Gray
# Write-Host "UUID:  $uuid"
# Write-Host "CPUID: $cpuId"
# Write-Host "------------------------------------"
# Write-Host "生成的 MD5 机器码:" -ForegroundColor Cyan
# Write-Host $machineCode.ToUpper()
# Write-Host "------------------------------------"