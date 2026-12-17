/// <summary>Stand der Leckprüfung eines Projekts, den Ablauf und Dialog teilen.</summary>
/// <remarks>
/// Stand der Leckprüfung eines Projekts (#1880), den Ablauf und Dialog teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.LeakSetup;

interface

uses
  System.SysUtils;

{$SCOPEDENUMS ON}

type
  /// <summary>Variante: Einfach = Speichermanager der RTL.</summary>
  TAtlasLeakChoice = (Simple, FastMM4, FastMM5);

  /// <summary>Art einer Zeile im Stand.</summary>
  TAtlasLeakLine = (Package, Source4, Source5, UsesUnit, UsesNotFirst, UsesNotDebug, Report, ReportNotDebug,
    DebugDefine, FileReport, Dll, TestProject, LeakMonitor);

  TAtlasLeakSource = record
    FileName: string;
    Version: string;
    OptionsFile: string;
  end;

  /// <summary>Eine Zeile im Stand: erfüllt oder nicht, mit Wert für den Text.</summary>
  TAtlasLeakStatus = record
    Line: TAtlasLeakLine;
    Ok: Boolean;
    Value: string;
  end;

  /// <summary>Antwort von atlas.server.leakSetup ohne Plan.</summary>
  TAtlasLeakSetupInfo = record
    Project: string;
    MainSource: string;
    Platform: string;
    IsPackage: Boolean;
    IsTestProject: Boolean;
    LeakMonitor: string;
    HasUses: Boolean;
    HasMainBlock: Boolean;
    Sources: array[TAtlasLeakChoice] of TAtlasLeakSource;
    /// <summary>Speichermanager im uses; Simple = keiner.</summary>
    UsesManager: TAtlasLeakChoice;
    UsesFirst: Boolean;
    UsesDebugOnly: Boolean;
    ReportLine: Integer;
    ReportDebugOnly: Boolean;
    DebugDefine: Boolean;
    FileReport: Boolean;
    DllName: string;
    DllFile: string;
    DllSource: string;
    DllTarget: string;
    /// <summary>Lässt sich die Variante einrichten (Quelle gefunden, Hauptblock und uses, kein anderer
    /// Speichermanager schon im uses)?</summary>
    function Available(AChoice: TAtlasLeakChoice): Boolean;
    /// <summary>Vorauswahl: der eingebundene, sonst FastMM5 vor FastMM4 vor Einfach.</summary>
    function Preselect: TAtlasLeakChoice;
    /// <summary>Zeilen des Stands in fester Reihenfolge.</summary>
    function Status: TArray<TAtlasLeakStatus>;
  end;

implementation

uses
  System.StrUtils;

function StatusLine(ALine: TAtlasLeakLine; AOk: Boolean; const AValue: string): TAtlasLeakStatus;
begin
  Result.Line := ALine;
  Result.Ok := AOk;
  Result.Value := AValue;
end;

function SourceText(const ASource: TAtlasLeakSource): string;
begin
  Result := ASource.FileName;
  if ASource.Version <> '' then
  begin
    Result := ASource.Version + ' · ' + Result;
  end;
end;

function UsesLines(const AInfo: TAtlasLeakSetupInfo): TArray<TAtlasLeakStatus>;
var
  mName: string;
begin
  mName := '';
  if AInfo.UsesManager <> TAtlasLeakChoice.Simple then
  begin
    mName := AInfo.Sources[AInfo.UsesManager].FileName;
    // Der Server liefert Windows-Pfade; ExtractFileName trennt nur an PathDelim (unter Windows '\', unter Linux
    // '/'), darum beide Trenner auf PathDelim angleichen.
    mName := StringReplace(StringReplace(mName, '\', PathDelim, [rfReplaceAll]), '/', PathDelim, [rfReplaceAll]);
    mName := ChangeFileExt(ExtractFileName(mName), '');
    if mName = '' then
    begin
      mName := IfThen(AInfo.UsesManager = TAtlasLeakChoice.FastMM4, 'FastMM4', 'FastMM5');
    end;
  end;
  Result := [StatusLine(TAtlasLeakLine.UsesUnit, mName <> '', mName)];
  if mName = '' then
  begin
    Exit;
  end;
  if not AInfo.UsesFirst then
  begin
    Result := Result + [StatusLine(TAtlasLeakLine.UsesNotFirst, False, mName)];
  end;
  if not AInfo.UsesDebugOnly then
  begin
    Result := Result + [StatusLine(TAtlasLeakLine.UsesNotDebug, False, mName)];
  end;
  Result := Result + [StatusLine(TAtlasLeakLine.DebugDefine, AInfo.DebugDefine, mName)];
end;

{ TAtlasLeakSetupInfo }

function TAtlasLeakSetupInfo.Available(AChoice: TAtlasLeakChoice): Boolean;
begin
  Result := not IsPackage and HasMainBlock;
  if Result and (AChoice <> TAtlasLeakChoice.Simple) then
  begin
    Result := (Sources[AChoice].FileName <> '') and HasUses and
      ((UsesManager = TAtlasLeakChoice.Simple) or (UsesManager = AChoice));
  end;
end;

function TAtlasLeakSetupInfo.Preselect: TAtlasLeakChoice;
begin
  if UsesManager <> TAtlasLeakChoice.Simple then
  begin
    Result := UsesManager;
  end
  else if Available(TAtlasLeakChoice.FastMM5) then
  begin
    Result := TAtlasLeakChoice.FastMM5;
  end
  else if Available(TAtlasLeakChoice.FastMM4) then
  begin
    Result := TAtlasLeakChoice.FastMM4;
  end
  else
  begin
    Result := TAtlasLeakChoice.Simple;
  end;
end;

function TAtlasLeakSetupInfo.Status: TArray<TAtlasLeakStatus>;
begin
  if IsPackage then
  begin
    Result := [StatusLine(TAtlasLeakLine.Package, False, ExtractFileName(MainSource))];
    Exit;
  end;
  Result := [
    StatusLine(TAtlasLeakLine.Source4, Sources[TAtlasLeakChoice.FastMM4].FileName <> '',
      SourceText(Sources[TAtlasLeakChoice.FastMM4])),
    StatusLine(TAtlasLeakLine.Source5, Sources[TAtlasLeakChoice.FastMM5].FileName <> '',
      SourceText(Sources[TAtlasLeakChoice.FastMM5]))];
  Result := Result + UsesLines(Self);
  Result := Result + [StatusLine(TAtlasLeakLine.Report, ReportLine > 0, IntToStr(ReportLine))];
  if (ReportLine > 0) and not ReportDebugOnly then
  begin
    Result := Result + [StatusLine(TAtlasLeakLine.ReportNotDebug, False, IntToStr(ReportLine))];
  end;
  Result := Result + [StatusLine(TAtlasLeakLine.FileReport, FileReport, ''),
    StatusLine(TAtlasLeakLine.Dll, DllFile <> '', IfThen(DllFile <> '', DllFile, DllName))];
  if IsTestProject then
  begin
    Result := Result + [StatusLine(TAtlasLeakLine.LeakMonitor, LeakMonitor <> '', LeakMonitor)];
  end;
end;

end.
