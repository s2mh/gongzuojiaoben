

function getEvents {
    try {
        # 定义服务地址和 SOAPAction
        $uri = "http://172.16.31.10:9999/ActiveDataService/"
        $soapAction = "http://tempuri.org/IActiveDataService/GetAllActiveEvents"

        # 构造 SOAP Envelope
        $soapEnvelope = @"
<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/">
    <s:Body>
    </s:Body>
</s:Envelope>

"@

        # 设置请求头
        $headers = @{
            "SOAPAction"   = $soapAction
            "Content-Type" = "text/xml; charset=utf-8"
        }

        # 发送请求
        $response = Invoke-WebRequest -Uri $uri -Method Post -Headers $headers -Body $soapEnvelope

        if ($response.StatusCode -eq 200) {
            [xml]$xmlDoc = $response.Content
            # 建议使用可选链式访问或直接转换
            $activeData = [array]$xmlDoc.Envelope.Body.GetAllActiveEventsResponse.GetAllActiveEventsResult.ActiveEvent

            
            # 1. 定义需要剔除的黑名单列表
            # $excludeList = @()
            $excludeList = @("门磁")

            # 2. 核心过滤逻辑：使用 -notin 检查 EventName 是否不在黑名单中
            # @() 确保即使只有一个元素也能正常过滤
            
            $rawEvents = @($activeData).Where({ $_.EventName -notin $excludeList })

            # 直接利用管道完成 过滤 + 对象转换
            $filteredEvents = @($rawEvents | ForEach-Object {
                [PSCustomObject]@{
                    equipName      = $_.EquipName
                    eventName      = $_.EventName
                    startTime      = $_.StartTime
                    lastUpdateTime = $_.LastUpdateTime
                }
            })
            return @{
                Success     = $true
                EventsCount = @($filteredEvents).Count
                EventseEvent = $filteredEvents
            }
        }
        else {
            Write-Output "Unexpected status code: $($response.StatusCode)"
            return @{
                Success = $false
                Error   = "Unexpected status code: $($response.StatusCode)"
            }
        }
    }
    catch {
        Write-Output "Unexpected system error"
        return @{
            Success = $false
            Error   = "Unexpected system error"
        }
    }
}

function sendSMS {
    param(
        [string]$phoneNumber,
        [string]$templateId
    )
    # 请求地址
    $uri = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/sendSMS"

    # 构造请求参数
    $body = @{
        phoneNumber = $phoneNumber
        signName    = "简效软件"
        templateId  = $templateId
    } | ConvertTo-Json -Depth 3

    # 发起请求
    Invoke-RestMethod `
        -Uri $uri `
        -Method Post `
        -Body ([System.Text.Encoding]::UTF8.GetBytes($body)) `
        -ContentType "application/json; charset=utf-8"

    # 输出结果
    # Write-Host $body
}

function send {
    param(
        [object]$Data,
        [string]$Doc,
        [string]$Name
    )
    $url = "https://jx-cloud-5g0ri1xh1e24b8d0-1301279735.ap-shanghai.app.tcloudbase.com/universalDBOperation"
    $body = @{ 
        collection = "cabinet"
        operation = "set"
        data = @{
            array = $Data
            name = $Name
        }
        doc = $Doc
    } | ConvertTo-Json -Depth 10 #根据返回参数的层级调整

    # $response = Invoke-RestMethod -Uri $url -Method Post -Body $jsonBody -ContentType "application/json"
    Invoke-RestMethod `
        -Uri $url `
        -Method Post `
        -Body ([System.Text.Encoding]::UTF8.GetBytes($body)) `
        -ContentType "application/json"
}

# send -Doc "guangqiongkexuelou2026"
# return

# 记录上次发送时间
$global:lastSendTime = (Get-Date).AddHours(-1)  # 初始化为一小时前
$global:lastWebTime = (Get-Date).AddHours(-1)  # 初始化为一小时前
$global:lastOKTime = (Get-Date).AddDays(-4)  # 修复：初始化这个变量

# 主循环：每隔 10 分钟执行一次
while ($true) {
    $response = getEvents
    foreach ($fruit in $response.EventseEvent) {
    Write-Host "水果: $fruit"
    Write-Host  @($response.EventseEvent).Count
}
    $now = Get-Date
    if ($response.Success) {
        Write-Host "故障数 $($response.EventsCount)"
        if ($response.EventsCount -gt 0) {
            $elapsed = ($now - $global:lastSendTime).TotalMinutes

            if ($elapsed -ge 60) {
                # send -Doc "guangqiongkexuelou2026"                
                send -Data $response.EventseEvent -Doc "guangqiongkexuelou2026" -Name "光琼科学楼"
                sendSMS -phoneNumber @("+8615880083031") -templateId "2553881"
                $global:lastSendTime = $now
            }
            else {
                Write-Output "有事件，但距离上次发送不足1小时，跳过。"
            }
        }
        else {            
            Write-Output "没有事件。"
            $elapsed = ($now - $global:lastOKTime).TotalDays
            if ($elapsed -ge 3) {
                $data = [PSCustomObject]@{
                    equipName      = ""
                    eventName      = "状态正常"
                    startTime      = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
                    lastUpdateTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"                    
                }
                send -Data @($data) -Doc "guangqiongkexuelou2026" -Name "光琼科学楼"
                # sendSMS -phoneNumber @("+8615880083031") -templateId "2553891"
                $global:lastOKTime = $now
            }
            else {
                Write-Output "无事件，但距离上次发送不足三天，跳过。"
            }
        }
    }
    else {
        Write-Output "机柜服务器宕机或者网络故障"
        $elapsed = ($now - $global:lastWebTime ).TotalMinutes
        if ($elapsed -ge 60) {
            sendSMS -phoneNumber @("+8615880083031") -templateId "2558026"            
            $data = [PSCustomObject]@{
                equipName      = ""
                eventName      = "无法连接到网络"
                startTime      = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
                lastUpdateTime = Get-Date -Format "yyyy-MM-dd HH:mm:ss"                    
            }
            send -Data @($data) -Doc "guangqiongkexuelou2026" -Name "光琼科学楼"
            $global:lastWebTime = $now
        }
        else {
            Write-Output "有网络问题，但距离上次发送不足1小时，跳过。"
        }
    }

    # 等待 10 分钟
    Start-Sleep -Seconds (10 * 60)
}