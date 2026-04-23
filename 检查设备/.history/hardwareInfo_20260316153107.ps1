

function Protect-Data {
    param (
        [string]$PlainText,
        [string]$KeyStr = "12345678901234567890123456789012", # 必须32位
        [string]$IvStr  = "1234567890123456"  # 必须16位
    )

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($PlainText)
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Mode = [System.Security.Cryptography.CipherMode]::CBC
    $aes.Padding = [System.Security.Cryptography.PaddingMode]::PKCS7
    $aes.Key = [System.Text.Encoding]::UTF8.GetBytes($KeyStr)
    $aes.IV = [System.Text.Encoding]::UTF8.GetBytes($IvStr)

    $encryptor = $aes.CreateEncryptor()
    $encryptedBytes = $encryptor.TransformFinalBlock($bytes, 0, $bytes.Length)
    
    return [Convert]::ToBase64String($encryptedBytes)
}


function send {
    param(
        [object]$Data
    )

    # 1. 配置密钥 (必须是 32 字节/字符) 和 IV (必须是 16 字节/字符)
    $keyText = "12345678901234567890123456789012" # 32位
    $ivText  = "1234567890123456"                 # 16位

    # 2. 准备要发送的数据 (PSCustomObject)
    $data = [PSCustomObject]@{
        collection = "hardware_info"
        operation = "add"
        data = $Data
    }
    $jsonString = $data | ConvertTo-Json -Compress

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

    $response = Invoke-RestMethod -Uri $url -Method Post -Body $body -ContentType "application/json"
    $response
    return
    # $Data | Add-Member collection "hardware_info"
    # $Data | Add-Member operation "add"

    $jsonData = @{
        collection = "hardware_info"
        operation = "add"
        data = $Data
    } | ConvertTo-Json -Depth 6 -Compress
    $secureBody = Protect-Data -PlainText $jsonData
    # 请求地址
    $uri = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/universalDBOperation"

    # 构造请求参数
    # $body = @{
    #     data = $secureBody
    # } | ConvertTo-Json -Depth 6 -Compress

    $jsonData
    $a = [System.Text.Encoding]::UTF8.GetBytes($jsonData)
    Write-Host $a

    # 发起请求
    $response = Invoke-RestMethod `
        -Uri $uri `
        -Method Post `
        -Body ([System.Text.Encoding]::UTF8.GetBytes($jsonData))`
        -ContentType "application/json; charset=utf-8"

    # 输出结果
    # Write-Host $body
    $response
}

# function send {
#     param(
#         [object]$Data
#     )
#     # 请求地址
#     $uri = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/universalDBOperation"

#     # 构造请求参数
#     $body = @{
#         collection  = "hardware_info"
#         operation   = "add"
#         data        = $Data
#     } | ConvertTo-Json -Depth 6 -Compress
#     $body

#     # 发起请求
#     $response = Invoke-RestMethod `
#         -Uri $uri `
#         -Method Post `
#         -Body ([System.Text.Encoding]::UTF8.GetBytes($body)) `
#         -ContentType "application/json; charset=utf-8"

#     # 输出结果
#     # Write-Host $body
#     $response
# }


# 1. 获取显卡详细信息
$gpu = Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, @{Name="VRAM_GB"; Expression={[Math]::Round($_.AdapterRAM / 1GB, 2)}}


# 2. 获取硬盘列表
$disks = (Get-CimInstance Win32_DiskDrive).Model -join " | "

# 3. 获取内存总容量
$totalMemory = "$(([Math]::Round((Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum / 1GB, 0))) GB"

# 4. 获取第一个物理网卡的 MAC 地址 (过滤掉虚拟和未连接的)
$mac = (Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.IPEnabled -eq $true }).MACAddress -join " / "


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

# 获取名称
$computerName = (Get-CimInstance Win32_OperatingSystem).CSName

# 获取第一个活跃的 IPv4 地址
$ip = (Get-CimInstance Win32_NetworkAdapterConfiguration -Filter "IPEnabled = 'True'").IPAddress | 
      Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' } | 
      Select-Object -First 1

# 6. 友好输出
Write-Host "------------------------------------"
Write-Host "硬件原始信息:" -ForegroundColor Gray
Write-Host "UUID:  $uuid"
Write-Host "CPUID: $cpuId"
Write-Host "------------------------------------"
Write-Host "生成的 MD5 机器码:" -ForegroundColor Cyan
Write-Host $machineCode.ToUpper()
Write-Host "------------------------------------"


# 5. 构建最终对象
$systemInfo = [PSCustomObject]@{
    # 将显卡信息按照 {名称, 驱动, 显存} 格式拼接
    GraphicsCard = "{0}, (Driver: {1}), {2}GB" -f $gpu[0].Name, $gpu[0].DriverVersion, $gpu[0].VRAM_GB
    Memory       = $totalMemory
    DiskModels   = $disks
    MACAddress   = $mac
    ComputerName = $computerName
    IPAddress    = $ip
}

# 打印结果
$systemInfo | Format-List

send -Data $systemInfo