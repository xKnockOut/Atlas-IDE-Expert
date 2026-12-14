unit Atlas.Tests.SbomProject;

// Gedachtes Delphi-Projekt für die Tests der Stückliste (#3613): Programm Kasse mit eigenen Units, einer
// Bibliothek (Spring4D mit Lizenzdatei, zwei Unterordnern), einer zweiten ohne Kennzeichen, einer Installation mit
// Quellen, einem Package der Projektgruppe, einer DLL und einer detaillierten Map-Datei. Alle Dateien liegen im
// Speicher (TFakeSbomFiles); Pfade im Windows-Stil.

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Atlas.Tests.SbomFiles;

type
  TSbomFixture = class
  public const
    cStamp = 46000.5;
    cBds = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';
    cExeFolder = 'C:\Work\Kasse\Win32\Release';
  private
    FKeep: ISbomFiles;
    procedure AddOwnFiles;
    procedure AddLibraryFiles;
    procedure AddInstallationFiles;
    procedure AddOutputFiles;
  public
    Files: TFakeSbomFiles;
    Inputs: TSbomInputs;
    constructor Create;
    destructor Destroy; override;
    /// <summary>Map-Datei neben der exe mit den Units AUnits (eine je Zeile als Segment) und der Zeit AStamp.
    /// </summary>
    procedure AddMap(const AUnits: array of string; AStamp: TDateTime);
  end;

/// <summary>Erste Komponente der Art AKind mit dem Namen AName in ADocument; False ohne.</summary>
function FindComponent(const ADocument: TSbomDocument; AKind: TSbomComponentKind; const AName: string;
  out AComponent: TSbomComponent): Boolean;

/// <summary>Eintrag von sbom.components mit den vier Feldern Ordnermaske, Name, Version und Lizenz (#3614).</summary>
function ComponentEntry(const AMatch, AName, AVersion, ALicense: string): TSbomComponentSetting;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Tests.PeFile;

const
  cProgram =
    'program Kasse;' + #10 +
    'uses' + #10 +
    '  Vcl.Forms,' + #10 +
    '  MainForm in ''MainForm.pas'',' + #10 +
    '  Common.Util,' + #10 +
    '  Spring.Collections;' + #10 +
    'begin end.';

  cMainForm =
    'unit MainForm;' + #10 +
    'interface' + #10 +
    'uses System.SysUtils, Vcl.Forms;' + #10 +
    'implementation' + #10 +
    'uses' + #10 +
    '{$IFDEF MSWINDOWS}' + #10 +
    '  WinOnly,' + #10 +
    '{$ELSE}' + #10 +
    '  PosixOnly,' + #10 +
    '{$ENDIF}' + #10 +
    '  Jedi.Strings, FireDAC.Comp.Client, Vendor.Grid, Missing.Thing;' + #10 +
    'procedure Open; begin LoadLibrary(''libeay32.dll''); end;' + #10 +
    'end.';

  cSettings = 'unit Settings; interface implementation end.';

procedure Add(AFiles: TFakeSbomFiles; const AName, AText: string);
begin
  AFiles.AddText(AName, AText, TSbomFixture.cStamp);
end;

function InstallUnit(const AName, AUses: string): string;
begin
  Result := 'unit ' + AName + '; interface uses ' + AUses + '; implementation end.';
end;

function MainProject: TProjectInfo;
var
  mUnit: TProjectUnit;
begin
  Result := Default(TProjectInfo);
  Result.FileName := 'C:\Work\Kasse\Kasse.dproj';
  Result.MainSource := 'C:\Work\Kasse\Kasse.dpr';
  Result.Config := 'Release';
  Result.Platform := 'Win32';
  Result.Namespaces := TArray<string>.Create('System', 'Vcl', 'Winapi');
  Result.SearchPaths := TArray<string>.Create('C:\Work\Kasse', 'C:\Work\Core');
  mUnit := Default(TProjectUnit);
  mUnit.Name := 'MainForm';
  mUnit.FileName := 'C:\Work\Kasse\MainForm.pas';
  Result.Units := [mUnit];
  Result.Properties := [TPair<string, string>.Create('DCC_ExeOutput', '.\$(Platform)\$(Config)'),
    TPair<string, string>.Create('VerInfo_IncludeVerInfo', 'true'),
    TPair<string, string>.Create('VerInfo_Keys', 'CompanyName=Wir;FileVersion=3.2.0.0;ProductName=Kasse')];
end;

function CoreProject: TProjectInfo;
var
  mUnit: TProjectUnit;
begin
  Result := Default(TProjectInfo);
  Result.FileName := 'C:\Work\Core\Core.dproj';
  Result.MainSource := 'C:\Work\Core\Core.dpk';
  Result.Config := 'Release';
  Result.Platform := 'Win32';
  mUnit := Default(TProjectUnit);
  mUnit.Name := 'Common.Util';
  mUnit.FileName := 'C:\Work\Core\Common.Util.pas';
  Result.Units := [mUnit];
  Result.Properties := [TPair<string, string>.Create('VerInfo_IncludeVerInfo', 'true'),
    TPair<string, string>.Create('VerInfo_MajorVer', '2'), TPair<string, string>.Create('VerInfo_MinorVer', '1')];
end;

{ TSbomFixture }

procedure TSbomFixture.AddOwnFiles;
begin
  Add(Files, 'C:\Work\.git\HEAD', 'ref');
  Add(Files, 'C:\Work\Kasse\Kasse.dproj', '<Project/>');
  Add(Files, 'C:\Work\Kasse\Kasse.dpr', cProgram);
  Add(Files, 'C:\Work\Kasse\MainForm.pas', cMainForm);
  Add(Files, 'C:\Work\Kasse\WinOnly.pas', cSettings.Replace('Settings', 'WinOnly'));
  Add(Files, 'C:\Work\Kasse\PosixOnly.pas', cSettings.Replace('Settings', 'PosixOnly'));
  // Projektgruppe: Package Core mit Common.Util
  Add(Files, 'C:\Work\Core\Core.dproj', '<Project/>');
  Add(Files, 'C:\Work\Core\Core.dpk',
    'package Core; requires rtl, vcl; contains Common.Util in ''Common.Util.pas''; end.');
  Add(Files, 'C:\Work\Core\Common.Util.pas', InstallUnit('Common.Util', 'System.Classes'));
end;

procedure TSbomFixture.AddLibraryFiles;
begin
  // Bibliothek Spring4D mit Lizenzdatei am obersten Ordner
  Add(Files, 'C:\Komponenten\Spring4D\LICENSE.txt', 'Apache License');
  Add(Files, 'C:\Komponenten\Spring4D\Source\Base\Spring.Base.pas', InstallUnit('Spring.Base', 'System.Classes'));
  Add(Files, 'C:\Komponenten\Spring4D\Source\Core\Spring.Collections.pas',
    InstallUnit('Spring.Collections', 'Spring.Base, System.Generics.Collections'));
  // Zweite Bibliothek daneben, mit README
  Add(Files, 'C:\Komponenten\Jedi\README.md', 'JEDI');
  Add(Files, 'C:\Komponenten\Jedi\Source\Jedi.Strings.pas', InstallUnit('Jedi.Strings', 'System.SysUtils'));
  // Dritte Bibliothek nur als Compilat (.dcu), mit Lizenzdatei am obersten Ordner
  Add(Files, 'C:\Komponenten\Vendor\LICENSE.txt', 'Commercial license');
  Files.AddBytes('C:\Komponenten\Vendor\Lib\Win32\Vendor.Grid.dcu', TBytes.Create(1, 2, 3), cStamp - 5);
end;

procedure TSbomFixture.AddInstallationFiles;
begin
  Add(Files, cBds + '\source\rtl\sys\System.SysUtils.pas', InstallUnit('System.SysUtils', 'System.Classes'));
  Add(Files, cBds + '\source\rtl\sys\System.Classes.pas', InstallUnit('System.Classes', 'System.Types'));
  Add(Files, cBds + '\source\rtl\sys\System.Types.pas', InstallUnit('System.Types', 'System.SysUtils'));
  Add(Files, cBds + '\source\rtl\common\System.Generics.Collections.pas', InstallUnit('System.Generics.Collections',
    'System.Classes'));
  Add(Files, cBds + '\source\vcl\Vcl.Forms.pas', InstallUnit('Vcl.Forms', 'System.Classes, Vcl.Controls'));
  Add(Files, cBds + '\source\vcl\Vcl.Controls.pas', InstallUnit('Vcl.Controls', 'System.Classes'));
  Add(Files, cBds + '\source\data\firedac\FireDAC.Comp.Client.pas', InstallUnit('FireDAC.Comp.Client',
    'System.Classes'));
end;

procedure TSbomFixture.AddOutputFiles;
begin
  // Ausgabeordner mit einer DLL
  Files.AddBytes(cExeFolder + '\libeay32.dll', TTestPeFile.WithVersion(1, 0, 2, 21, 'OpenSSL Project', 'OpenSSL', ''),
    cStamp);
  Files.AddBytes(cExeFolder + '\Kasse.exe', TTestPeFile.WithVersion(3, 2, 0, 0, 'Wir', 'Kasse', ''), cStamp + 1);
end;

constructor TSbomFixture.Create;
begin
  inherited Create;
  Files := TFakeSbomFiles.Create;
  FKeep := Files;
  AddOwnFiles;
  AddLibraryFiles;
  AddInstallationFiles;
  AddOutputFiles;
  Inputs := Default(TSbomInputs);
  Inputs.Project := MainProject;
  Inputs.Defines := TArray<string>.Create('MSWINDOWS', 'WIN32', 'CPUX86', 'RELEASE');
  Inputs.LibraryDefines := TArray<string>.Create('MSWINDOWS', 'WIN32', 'CPUX86');
  Inputs.LibraryPaths := TArray<string>.Create('C:\Komponenten\Spring4D\Source\Base',
    'C:\Komponenten\Spring4D\Source\Core', 'C:\Komponenten\Jedi\Source', 'C:\Komponenten\Vendor\Lib\Win32',
    cBds + '\source\rtl\sys',
    cBds + '\source\rtl\common', cBds + '\source\vcl', cBds + '\source\data\firedac');
  Inputs.BdsRoot := cBds;
  Inputs.BdsVersion := '37.0';
  Inputs.GroupProjects := [CoreProject];
  Inputs.Files := Files;
  Inputs.ToolName := 'Atlas';
  Inputs.ToolVersion := '2.5.0';
  Inputs.Timestamp := EncodeDate(2026, 12, 8) + EncodeTime(21, 40, 0, 0);
end;

destructor TSbomFixture.Destroy;
begin
  Inputs.Files := nil;
  FKeep := nil;
  inherited;
end;

procedure TSbomFixture.AddMap(const AUnits: array of string; AStamp: TDateTime);
var
  mText, mName: string;
begin
  mText := ' Start         Length     Name                   Class' + #10 + 'Detailed map of segments' + #10;
  for mName in AUnits do
  begin
    mText := mText + ' 0001:00001000 00000F28H C=CODE     S=.text    G=(none)   M=' + mName + '   ACBP=A9' + #10;
  end;
  mText := mText + 'Line numbers for Kasse(Kasse.dpr) segment .text' + #10;
  Files.AddText(cExeFolder + '\Kasse.map', mText, AStamp);
end;

function FindComponent(const ADocument: TSbomDocument; AKind: TSbomComponentKind; const AName: string;
  out AComponent: TSbomComponent): Boolean;
var
  mComponent: TSbomComponent;
begin
  Result := False;
  AComponent := Default(TSbomComponent);
  for mComponent in ADocument.Components do
  begin
    if (mComponent.Kind = AKind) and SameText(mComponent.Name, AName) then
    begin
      AComponent := mComponent;
      Exit(True);
    end;
  end;
end;

function ComponentEntry(const AMatch, AName, AVersion, ALicense: string): TSbomComponentSetting;
begin
  Result := Default(TSbomComponentSetting);
  Result.Match := AMatch;
  Result.Name := AName;
  Result.Version := AVersion;
  Result.License := ALicense;
end;

end.
