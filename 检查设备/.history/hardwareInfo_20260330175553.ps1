# === 自启动逻辑（只在第一次运行时执行一次）===
$ExePath = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName   # 获取当前 EXE 完整路径（编译后也能用）
$RegPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$AppName = "computer_info_66"   # ← 改成你想要的名字，比如 "公司工具"

# 检查是否已经设置过（防止重复添加）
if (-not (Get-ItemProperty -Path $RegPath -Name $AppName -ErrorAction SilentlyContinue)) {
    Set-ItemProperty -Path $RegPath -Name $AppName -Value "`"$ExePath`""
    Write-Host "✅ 已成功设置开机自动启动！以后每次开机都会自动运行。" -ForegroundColor Green
    # Start-Sleep -Seconds 3   # 让同事看到提示
}
# === 你的原有脚本代码从这里开始 ===

# ====================== 网络连通性检测函数 ======================
function Test-InternetConnection {
    try {
        # Ping Google DNS（8.8.8.8），只 ping 1 次，静默模式
        $connected = Test-Connection -ComputerName "223.5.5.5" -Count 1 -Quiet -ErrorAction SilentlyContinue
        return $connected
    }
    catch {
        return $false
    }
}

# ====================== 使用示例（放在你需要网络的代码前面） ======================
if (-not (Test-InternetConnection)) {
    # 加载弹窗组件（即使你用了 -noConsole 打包成 EXE，也能弹出提示）
    Add-Type -AssemblyName System.Windows.Forms
    
    # [System.Windows.Forms.MessageBox]::Show(
    #     "❌ 网络未接通！`n请检查 WiFi/网线是否正常，`n点击确定后脚本会自动重试 5 次（每10秒一次）。", 
    #     "网络提示", 
    #     "OK", 
    #     "Warning"
    # ) | Out-Null
    
    # 自动重试逻辑（给同事省事，不懂操作也没关系）
    $retry = 0
    while (-not (Test-InternetConnection) -and $retry -lt 240) {
        Start-Sleep -Seconds 30
        $retry++
    }
    
    # 重试失败后最终提示
    if (-not (Test-InternetConnection)) {
        # Write-Host "xxxx"
        # [System.Windows.Forms.MessageBox]::Show("网络仍未接通，脚本无法继续运行，请联系 IT 帮忙！", "错误", "OK", "Error") | Out-Null
        exit  # 退出脚本
    }
}

# ====================== 你的原有网络代码从这里开始 ======================
# 比如：Invoke-WebRequest、下载文件、API 调用等...
# Write-Host "✅ 网络已接通，开始执行任务..." -ForegroundColor Green

function send {
    param(
        [object]$Data,
        [object]$Doc
    )

    # 1. 配置密钥 (必须是 32 字节/字符) 和 IV (必须是 16 字节/字符)
    $keyText = "45415468745343464698946454651564" # 32位
    $ivText  = "1767187678681776"                 # 16位

    # 2. 准备要发送的数据 (PSCustomObject)
    $jsonData = [PSCustomObject]@{
        collection = "hardware_info"
        operation = "set"
        data = $Data
        doc = $Doc
    }
    $jsonString = $jsonData | ConvertTo-Json -Compress

    # 3. 加密逻辑
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Key = [System.Text.Encoding]::UTF8.GetBytes($keyText)
    $aes.IV = [System.Text.Encoding]::UTF8.GetBytes($ivText)

    $encryptor = $aes.CreateEncryptor()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($jsonString)
    $encryptedBytes = $encryptor.TransformFinalBlock($bytes, 0, $bytes.Length)

    # 转换为 Base64 字符串以便传输
    $encryptedBase64 = [Convert]::ToBase64String($encryptedBytes)

    # 4. 发起请求
    $url = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/universalDBOperation"
    $body = @{ payload = $encryptedBase64 } | ConvertTo-Json

    Invoke-RestMethod -Uri $url -Method Post -Body $body -ContentType "application/json"
    # $response = Invoke-RestMethod -Uri $url -Method Post -Body $body -ContentType "application/json"
    # $response
}

# 1. 获取显卡详细信息
$gpu = Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, @{Name="VRAM_GB"; Expression={[Math]::Round($_.AdapterRAM / 1GB, 2)}}


# 2. 获取硬盘列表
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
# Write-Host "硬盘信息: $disks"

# 获取所有内存信息
$memModules = Get-CimInstance Win32_PhysicalMemory

# 构建字符串
# 格式：制造商 容量GB 型号
$memoryString = ($memModules | ForEach-Object {
    $capacityGB = [Math]::Round($_.Capacity / 1GB, 0)
    "$($_.Manufacturer.Trim()) $($_.PartNumber.Trim()) ${capacityGB}GB"
}) -join ", "
# 输出结果
# Write-Host "拼接结果: $memoryString"

# 4. 获取第一个物理网卡的 MAC 地址 (过滤掉虚拟和未连接的)
# $mac = (Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }).MACAddress -join " / "
$mac = (Get-CimInstance Win32_NetworkAdapterConfiguration | 
        Where-Object { 
            $_.IPEnabled -eq $true -and 
            $_.MACAddress -ne $null -and
            $_.Description -notmatch "Virtual|VMware|VirtualBox|Hyper-V|Bluetooth"
        } | 
        Select-Object -First 1).MACAddress
# Write-Host "物理网卡MAC: $mac"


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

# 获取名称
$computerName = (Get-CimInstance Win32_OperatingSystem).CSName

# 获取第一个活跃的 IPv4 地址
$ip = (Get-CimInstance Win32_NetworkAdapterConfiguration -Filter "IPEnabled = 'True'").IPAddress | 
      Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' } | 
      Select-Object -First 1

# 6. 友好输出
# Write-Host "------------------------------------"
# Write-Host "硬件原始信息:" -ForegroundColor Gray
# Write-Host "UUID:  $uuid"
# Write-Host "CPUID: $cpuId"
# Write-Host "------------------------------------"
# Write-Host "生成的 MD5 机器码:" -ForegroundColor Cyan
# Write-Host $machineCode.ToUpper()
# Write-Host "------------------------------------"

#网段
$subnet = $ip -replace '\.\d+$', '.0'
$lastOctet = [int]$ip.Split('.')[-1]
$lastOctet


# 5. 构建最终对象
$systemInfo = [PSCustomObject]@{
    # 将显卡信息按照 {名称, 驱动, 显存} 格式拼接
    GraphicsCard = "{0}, (Driver: {1}), {2}GB" -f $gpu[0].Name, $gpu[0].DriverVersion, $gpu[0].VRAM_GB
    Memory       = $memoryString
    DiskModels   = $disks
    MACAddress   = $mac
    ComputerName = $computerName
    IPAddress    = $ip
    Subnet       = $subnet
    LastOctet    = $lastOctet
}

# 打印结果
# $systemInfo | Format-List

$doc = $mac + '_' + $ip

send -Data $systemInfo -Doc $doc

exit 0