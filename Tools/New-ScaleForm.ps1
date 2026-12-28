<#
.SYNOPSIS
    Erzeugt das große Formular für den Satz „scale“ des Selbsttests (Tests/Ide/Scale, #4381).

.DESCRIPTION
    Atlas-Struktur und Ereignis-Karte lesen alle Komponenten des Formulars im Designer. Ein Hänger, der mit der Zahl der
    Komponenten wächst, fällt an kleinen Formularen nicht auf, und die Formulare dieses Repositorys sind klein (die
    Fenster entstehen im Code). Dieses Skript schreibt darum Scale.BigForm.pas und Scale.BigForm.dfm: Panels mit
    Beschriftungen, Eingabefeldern und Schaltflächen, dazu Zeitgeber, jedes Feld und jede Schaltfläche mit Ereignis.
    Gleiche Parameter ergeben dieselben Dateien; nach einer Änderung hier neu ausführen und beide Dateien einchecken.

.PARAMETER Panels
    Zahl der Panels; je Panel entstehen 40 Komponenten darin.
.PARAMETER Timers
    Zahl der Zeitgeber (nichtvisuelle Komponenten).
#>
[CmdletBinding()]
param(
    [int] $Panels = 40,
    [int] $Timers = 60,
    [string] $Folder = (Join-Path (Split-Path -Parent $PSScriptRoot) 'Tests/Ide/Scale')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$LabelCount = 25
$EditCount = 10
$ButtonCount = 5

$Fields = [System.Collections.Generic.List[string]]::new()
$Methods = [System.Collections.Generic.List[string]]::new()
$Dfm = [System.Collections.Generic.List[string]]::new()

# Ein Objekt der DFM; ohne Kinder. Trägt auch das Feld der Klasse ein.
function Add-Object([int] $Level, [string] $Name, [string] $Class, [string[]] $Lines) {
    $Pad = '  ' * $Level
    $Fields.Add("    ${Name}: $Class;")
    $Dfm.Add("${Pad}object ${Name}: $Class")
    foreach ($Line in $Lines) { $Dfm.Add("$Pad  $Line") }
}

function Add-Bounds([int] $Left, [int] $Top, [int] $Width, [int] $Height) {
    return @("Left = $Left", "Top = $Top", "Width = $Width", "Height = $Height")
}

foreach ($Line in @('object ScaleBigForm: TScaleBigForm') + ((Add-Bounds 0 0 1200 800) | ForEach-Object { "  $_" }) + @(
        "  Caption = 'Scale'", '  Color = clBtnFace', '  Font.Charset = DEFAULT_CHARSET', '  Font.Color = clWindowText',
        '  Font.Height = -12', "  Font.Name = 'Segoe UI'", '  Font.Style = []', '  TextHeight = 15')) {
    $Dfm.Add($Line)
}

for ($Panel = 1; $Panel -le $Panels; $Panel++) {
    $Column = ($Panel - 1) % 8
    $Row = [math]::Floor(($Panel - 1) / 8)
    $Methods.Add("Panel${Panel}Changed")
    $Methods.Add("Panel${Panel}Clicked")
    Add-Object 1 "Panel$Panel" 'TPanel' ((Add-Bounds ($Column * 148) ($Row * 158) 144 154) + "TabOrder = $($Panel - 1)")
    for ($Item = 1; $Item -le $LabelCount; $Item++) {
        $Bounds = Add-Bounds (4 + (($Item - 1) % 5) * 28) (4 + [math]::Floor(($Item - 1) / 5) * 14) 26 13
        Add-Object 2 "Label${Panel}_$Item" 'TLabel' ($Bounds + "Caption = 'L$Item'")
        $Dfm.Add('    end')
    }
    for ($Item = 1; $Item -le $EditCount; $Item++) {
        $Bounds = Add-Bounds (4 + (($Item - 1) % 5) * 28) (76 + [math]::Floor(($Item - 1) / 5) * 24) 26 23
        Add-Object 2 "Edit${Panel}_$Item" 'TEdit' ($Bounds + "TabOrder = $($Item - 1)" + "OnChange = Panel${Panel}Changed")
        $Dfm.Add('    end')
    }
    for ($Item = 1; $Item -le $ButtonCount; $Item++) {
        $Bounds = Add-Bounds (4 + ($Item - 1) * 28) 126 26 22
        Add-Object 2 "Button${Panel}_$Item" 'TSpeedButton' ($Bounds + "Caption = 'B$Item'" + "OnClick = Panel${Panel}Clicked")
        $Dfm.Add('    end')
    }
    $Dfm.Add('  end')
}
for ($Timer = 1; $Timer -le $Timers; $Timer++) {
    if ($Timer -eq 1) { $Methods.Add('TimerElapsed') }
    Add-Object 1 "Timer$Timer" 'TTimer' @('Enabled = False', 'OnTimer = TimerElapsed',
        "Left = $(8 + (($Timer - 1) % 20) * 56)", "Top = $(616 + [math]::Floor(($Timer - 1) / 20) * 56)")
    $Dfm.Add('  end')
}
$Dfm.Add('end')

$Pas = [System.Collections.Generic.List[string]]::new()
$Pas.AddRange([string[]] @(
        '/// <summary>Großes Formular für den Satz „scale“ des Selbsttests.</summary>',
        '/// <remarks>Erzeugt von Tools/New-ScaleForm.ps1 (#4381); nicht von Hand ändern. Gehört zu keinem Projekt: Der',
        '/// Selbsttest öffnet es im Designer, damit Atlas-Struktur und Ereignis-Karte viele Komponenten lesen.</remarks>',
        'unit Scale.BigForm;', '', 'interface', '', 'uses', '  System.Classes,', '  Vcl.Buttons,', '  Vcl.Controls,',
        '  Vcl.ExtCtrls,', '  Vcl.Forms,', '  Vcl.StdCtrls;', '', 'type', '  TScaleBigForm = class(TForm)'))
$Pas.AddRange($Fields)
foreach ($Method in $Methods) { $Pas.Add("    procedure $Method(Sender: TObject);") }
$Pas.AddRange([string[]] @('  end;', '', 'implementation', '', '{$R *.dfm}', ''))
foreach ($Method in $Methods) {
    $Pas.AddRange([string[]] @("procedure TScaleBigForm.$Method(Sender: TObject);", 'begin', '  Tag := Tag + 1;', 'end;', ''))
}
$Pas.Add('end.')

[void] (New-Item -ItemType Directory -Force $Folder)
$Utf8Bom = [System.Text.UTF8Encoding]::new($true)
[System.IO.File]::WriteAllText((Join-Path $Folder 'Scale.BigForm.pas'), ($Pas -join "`r`n") + "`r`n", $Utf8Bom)
[System.IO.File]::WriteAllText((Join-Path $Folder 'Scale.BigForm.dfm'), ($Dfm -join "`r`n") + "`r`n",
    [System.Text.UTF8Encoding]::new($false))
Write-Host "$($Fields.Count) Komponenten, $($Methods.Count) Methoden in $Folder"
