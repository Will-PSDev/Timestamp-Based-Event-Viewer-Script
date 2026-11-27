#This is a brief Powershell script that pulls logs between two timestamps
#declare variables
param (
    #Time Parameters
    [DateTime]$end = (Get-Date), #last timestamp that will be included in output, defaults to current time
    [DateTime]$start = ($end.AddMinutes(-30)), #earliest timestamp that will be included in output,defaults to 30 minutes prior to $end
    
    #Intervals
    [Parameter(ParameterSetName = 'hour')]
    [switch]$hour, #triggers an if statement where the value of $start is set to 1 hour before the value of $end
    [Parameter(ParameterSetName = '6hours')]
    [switch]$6hours, #triggers a switch condition where the value of $start is set to 6 hours before the value of $end
    [Parameter(ParameterSetName = 'halfday')]
    [switch]$halfday, #triggers a switch condition where the value of $start is set to half a day before the value of $end
    [Parameter(ParameterSetName = 'day')]
    [switch]$day, #triggers an if statement where the value of $start is set to 1 day before the value of $end
    [Parameter(ParameterSetName = 'week')]
    [switch]$week, #triggers a switch condition where the value of $start is set to 1 week before the value of $end
    
    #Other Parameters
    [switch]$powershell, #toggles the output of powershell logs
    [switch]$security, #toggles security logs
    [switch]$all, #toggles all logs
    [string]$message, #dual use, if this parameter is refrenced triggers if condition where events are matched to the string assigned to message
    [switch]$excludeCommonIDs, #excludes a list of common events that quite often appear
    [string]$filepath, #dual use, if parameter is refrenced triggers logs to be dumped to a file at the specified path
    [switch]$excludeInformation, #switch to exclude all informational logs
    [switch]$descending, #when called reverses the order of logs output
    [switch]$toTerminal #when specifed and filepath is specified
)
#function that handles complex event filtering for new conditions
function New-EventFilter {
    param(
        [string]$message,
        [int[]]$excludeID,
        [string[]]$ExcludeLevel
    )
    {
        #if logic to find specific message
        if ($message -and $_.Message -notlike "*$message*") {
            return $false
        }
        #if logic to exclude certain IDs
        if ($excludeID -and $_.Id -in $excludeID){
            return $false
        }
        if ($ExcludeLevel -and $_.LevelDisplayName -in $ExcludeLevel) {
            return $false
        }

        return $true
    }.GetNewClosure()
}

#Logic to determine what time interval to use if a time interval parameter is called
switch ($PSCmdlet.ParameterSetName){
    'hour' {$start = (($end).AddHours(-1));} #if hour is called, sets $start to 1 hour prior to $end
    '6hours' {$start = (($end).AddHours(-6));} #if 6hours is called, sets $start to 6 hours prior to $end
    'halfday' {$start = (($end).AddHours(-12));} #if halfday is called, sets $start to half a day prior to $end
    'day' {$start = (($end).AddDays(-1));} #if day is called, sets $start to 1 day prior to $end
    'week' {$start = (($end).AddDays(-7));} #if day is called, sets $start to 1 week prior to $end
}

#ifcondition to initialize list of pre-excluded event IDs
if($excludeCommonIDs){
    [int[]]$excludeID = 7036, 16384, 16394;
}

#If Logic to build what conditions may exist
$filterParams = @{}

if ($message) {
    $filterParams['message'] = $message
}

if ($excludeCommonIDs) {
    $filterParams['excludeID'] = $excludeID
}

if ($excludeInformation) {
    $filterParams['ExcludeLevel'] = "Information"
}

# Build filter if at least one condition exists
if ($filterParams.Count -gt 0) {
    $filter = New-EventFilter @filterParams
}

#checks if any restrictive search attributes exits and creates a custom filter before running the search query
if ($filter){  
    $events = Get-WinEvent -FilterHashtable @{ 
        LogName =  'Application', 'HardwareEvents', 'System'
        StartTime =  $start 
        EndTime =  $end 
    } | Where-Object $filter
    if($security -or $all){ #only executes if security or all logs are toggled on
        $events += Get-WinEvent -FilterHashtable @{ 
            LogName =  'Security' 
            StartTime =  $start 
            EndTime =  $end 
        } | Where-Object $filter
    }
    if($powershell -or $all){ #only executes if powershell or all logs are toggled on
        $events += Get-WinEvent -FilterHashtable @{ 
            LogName =  'Windows PowerShell' 
            StartTime =  $start 
            EndTime =  $end 
        } | Where-Object $filter
    }
}

#if search term value doesn't exist simply compares timestamps
else {
    $events = Get-WinEvent -FilterHashtable @{ 
        LogName =  'Application', 'HardwareEvents', 'System'
        StartTime =  $start 
        EndTime =  $end
    };
    if($security -or $all){ #only executes if security or all logs are toggled on
        $events += Get-WinEvent -FilterHashtable @{ 
            LogName =  'Security' 
            StartTime =  $start 
            EndTime =  $end
        };
    }
    if($powershell -or $all){ #only executes if powershell or all logs are toggled on
        $events += Get-WinEvent -FilterHashtable @{ 
            LogName =  'Windows PowerShell' 
            StartTime =  $start 
            EndTime =  $end
        };
    }
}

$logOutput = $Events | Sort-Object -Property TimeCreated -Descending:$descending | Format-Table -Property TimeCreated, Id, RecordID, LevelDisplayName, ProviderName, Message, -AutoSize;
if($filepath){
    if (Test-Path -Path $filepath) {
        $overwritelog = Read-Host "A previous log for system repair script already exists, overwrie log? Y/n";
        if ($overwritelog -eq "Y"){
            Clear-Content -Path $logFile;
        }
    }
    if($toTerminal){
        $logOutput | Tee-Object -FilePath $filepath -Append;
    }
    else{
        $logOutput | Out-File $filepath -append;
    }
}
else{
    $logOutput
}

$Events | Sort-Object -Property TimeCreated | Format-Table -Property TimeCreated, Id, LevelDisplayName, ProviderName, Message -AutoSize;

