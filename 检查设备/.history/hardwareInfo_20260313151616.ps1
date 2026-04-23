
function Send-Sms {
    # 取消注释参数，让函数更通用
    param(
        [string]$PhoneNumber = "13800000000",
        [string]$SignName = "简效软件"
    )

    $uri = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/universalDBOperation"

    # 1. 构造对象
    $payload = @{
        collection = "hardware_info"
        operation  = "add"
        data       = @{
            signName    = $SignName
            phoneNumber = $PhoneNumber
            timestamp   = (Get-Date -Format "yyyy-MM-dd HH:mm:ss") # 建议加上时间戳方便排查
        }
    }

    # 2. 转换为压缩的 JSON
    $jsonBody = $payload | ConvertTo-Json -Depth 10 -Compress

    # 3. 发起请求
    try {
        # 使用 UTF8 字节流发送，彻底杜绝中文乱码
        $utf8Bytes = [System.Text.Encoding]::UTF8.GetBytes($jsonBody)
        
        $response = Invoke-RestMethod `
            -Uri $uri `
            -Method Post `
            -Body $utf8Bytes `
            -ContentType "application/json; charset=utf-8"

        return $response
    }
    catch {
        Write-Error "请求失败: $_"
        return $null
    }
}

# 调用函数
Send-Sms -PhoneNumber "12345678910"
return

# 1. 获取显卡详细信息
$gpu = Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, @{Name="VRAM_GB"; Expression={[Math]::Round($_.AdapterRAM / 1GB, 2)}}


# 2. 获取硬盘列表
$disks = (Get-CimInstance Win32_DiskDrive).Model -join " | "

# 3. 获取内存总容量
$totalMemory = "$(([Math]::Round((Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB, 0))) GB"

# 4. 获取第一个物理网卡的 MAC 地址 (过滤掉虚拟和未连接的)
$mac = (Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }).MACAddress -join " / "

# 5. 构建最终对象
$systemInfo = [PSCustomObject]@{
    # 将显卡信息按照 {名称, 驱动, 显存} 格式拼接
    GraphicsCard = "{0}, (Driver: {1}), {2}GB" -f $gpu[0].Name, $gpu[0].DriverVersion, $gpu[0].VRAM_GB
    Memory       = $totalMemory
    DiskModels   = $disks
    MACAddress   = $mac
}

# 打印结果
$systemInfo | Format-List

# 1. 获取硬件原始 ID
$uuid = (Get-CimInstance Win32_ComputerSystemProduct).UUID
$cpuId = (Get-CimInstance Win32_Processor).ProcessorId

# 2. 数据清洗：去除空格并转为大写，确保计算哈希前字符串的一致性
$rawString = ("{0}{1}" -f $uuid, $cpuId).Replace(" ", "").ToUpper()

# 3. 创建 MD5 哈希对象
$md5 = [System.Security.Cryptography.MD5]::Create()

# 4. 计算哈希值
$stringBytes = [System.Text.Encoding]::UTF8.GetBytes($rawString)
$hashBytes = $md5.ComputeHash($stringBytes)

# 5. 将字节数组转换为 32 位十六进制字符串
$machineCode = ($hashBytes | ForEach-Object { $_.ToString("x2") }) -join ""

# 6. 友好输出
Write-Host "------------------------------------"
Write-Host "硬件原始信息:" -ForegroundColor Gray
Write-Host "UUID:  $uuid"
Write-Host "CPUID: $cpuId"
Write-Host "------------------------------------"
Write-Host "生成的 MD5 机器码:" -ForegroundColor Cyan
Write-Host $machineCode.ToUpper()
Write-Host "------------------------------------"