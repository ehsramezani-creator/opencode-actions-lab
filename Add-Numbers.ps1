[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$NumberCulture = [System.Globalization.CultureInfo]::InvariantCulture

function ConvertTo-Number {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Text
    )

    $Value = 0.0
    $Parsed = [double]::TryParse(
        $Text.Trim(),
        [System.Globalization.NumberStyles]::Float,
        $NumberCulture,
        [ref]$Value
    )

    if (!$Parsed -or [double]::IsNaN($Value) -or [double]::IsInfinity($Value)) {
        throw [System.FormatException]::new(
            "'$Text' is not a valid number. Enter a value such as 12 or 3.14."
        )
    }

    return $Value
}

function Read-Number {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Prompt
    )

    while ($true) {
        if ([Console]::IsInputRedirected) {
            Write-Host -NoNewline ($Prompt + ": ")
            $Text = [Console]::In.ReadLine()
            if ($null -eq $Text) {
                throw [System.IO.EndOfStreamException]::new("No input was provided.")
            }
        }
        else {
            $Text = Read-Host -Prompt $Prompt
        }

        try {
            return ConvertTo-Number -Text $Text
        }
        catch [System.FormatException] {
            Write-Warning $_.Exception.Message
        }
    }
}

try {
    $FirstNumber = Read-Number -Prompt "Enter the first number"
    $SecondNumber = Read-Number -Prompt "Enter the second number"
}
catch {
    Write-Error -Message ("Could not read a number: " + $_.Exception.Message) -ErrorAction Continue
    exit 1
}

$Sum = $FirstNumber + $SecondNumber
Write-Output ("Sum: " + $Sum.ToString($NumberCulture))
