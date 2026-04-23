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
    $url = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/LabComputerReport"
    $body = @{ payload = $encryptedBase64 } | ConvertTo-Json

    Invoke-RestMethod -Uri $url -Method Post -Body $body -ContentType "application/json"
    # $response = Invoke-RestMethod -Uri $url -Method Post -Body $body -ContentType "application/json"
    # $response
}

# 1. 获取显卡详细信息
$gpu = Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, @{Name="VRAM_GB"; Expression={[Math]::Round($_.AdapterRAM / 1GB, 2)}}


$disks = (Get-CimInstance Win32_DiskDrive -Filter "InterfaceType != 'USB'" | ForEach-Object {
    # 1. 安全获取 Size (防止某些虚拟驱动器 Size 为空)
    $sizeBytes = $_.Size
    if (-not $sizeBytes) { return } # 如果没有大小信息，跳过该驱动器

    # 2. 修正单位换算逻辑 (注意乘号 *)
    # 阈值设为 1.5TB 左右比较合适，这样 1TB 的硬盘显示为 GB，2TB 的显示为 TB
    if ($sizeBytes -gt (1.5 * 1TB)) {
        $sizeFormatted = [Math]::Round($sizeBytes / 1TB, 2) # TB 保留 2 位小数
        $unit = "TB"
    } else {
        $sizeFormatted = [Math]::Round($sizeBytes / 1GB, 0) # GB 取整
        $unit = "GB"
    }
    
    # 3. 优化型号显示：去掉首尾空格，并将中间连续的多个空格替换为单个空格
    $modelClean = ($_.Model -replace '\s+', ' ').Trim()
    
    # 拼接结果
    "$modelClean (${sizeFormatted}${unit})"
}) -join " | "

# Write-Host $disks

# 获取所有内存信息
$memModules = Get-CimInstance Win32_PhysicalMemory

# 1. 预处理：构建统一的标识字符串并计算容量
# 我们先生成一个包含 "制造商 型号 (容量GB)" 的列表
$memoryList = $memModules | ForEach-Object {
    # 安全处理制造商
    $manufacturer = if ($_.Manufacturer) { $_.Manufacturer.Trim() } else { "Unknown" }
    
    # 安全处理型号
    $partNumber = if ($_.PartNumber) { $_.PartNumber.Trim() } else { "N/A" }
    
    # 容量计算
    $capacityGB = [Math]::Round($_.Capacity / 1GB, 0)
    
    # 返回一个带有统一格式的字符串对象
    return "$manufacturer $partNumber (${capacityGB}GB)"
}

# 2. 分组：将相同的字符串归类
# Group-Object 会自动计算每个相同字符串出现的次数 (Count) 和 内容 (Name)
$groupedMemory = $memoryList | Group-Object

# 3. 构建最终结果
$memoryString = ($groupedMemory | ForEach-Object {
    if ($_.Count -gt 1) {
        # 如果数量大于1，显示 "内容 × 数量"
        "$($_.Name) * $($_.Count)"
    } else {
        # 如果只有1个，直接显示内容
        $_.Name
    }
}) -join " | "

$primaryMac = Get-CimInstance Win32_NetworkAdapterConfiguration | 
    Where-Object { 
        # 1. 必须已启用 IP (排除未连接或无效的)
        $_.IPEnabled -eq $true -and 
        # 2. MAC 地址不能为空
        $_.MACAddress -ne $null -and
        # 3. 排除常见的虚拟网卡、蓝牙和回环接口
        $_.Description -notmatch "Virtual|VMware|VirtualBox|Hyper-V|Bluetooth|Loopback"
    } | 
    # 4. 按接口索引排序，确保优先获取系统认为的“主”网卡 (通常是以太网或Wi-Fi)
    Sort-Object InterfaceIndex | 
    # 5. 取第一个
    Select-Object -First 1

# 安全获取 MAC 地址字符串 (防止 $primaryMac 为空时报错)
$mac = if ($primaryMac) { $primaryMac.MACAddress } else { "Not Found" }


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
# $lastOctet = [int]$ip.Split('.')[-1]
$lastOctet = [int]$ip.Split('.')[-1]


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
# $systemInfo

$doc = $mac + '_' + $ip

send -Data $systemInfo -Doc $doc

exit 0