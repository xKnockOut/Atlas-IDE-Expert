/// <summary>Bau-Zwilling: Ziele, Kommandozeile und Ergebnis eines Builds in einer zweiten IDE.</summary>
/// <remarks>
/// Bau-Zwilling (#2303), Rechnung ohne VCL, Open Tools API und Prozesse: Atlas lässt die Projektgruppe von einer
/// zweiten
/// IDE im eigenen Registry-Profil bauen (Tools/Build-Ide.ps1) und zeigt das Ergebnis in der eigenen IDE.
/// - ParseTargets liest build.twin.targets („Win64/Debug, Win32/Debug“; Plattform und Konfiguration, die Konfiguration
///   darf fehlen).
/// - Arguments setzt die Kommandozeile des Skripts zusammen (ein Aufruf je Ziel).
/// - ParseResult wertet das JSON des Skripts aus ({"ok", "summary", "steps": [{project, ok, seconds, messages[],
///   reason}]}) und macht daraus die Zeilen der Mehrfach-Builds (Atlas.Plugin.Build.Contract.Matrix): je Projekt
///   und Plattform eine Zeile mit Ergebnis, Dauer, Zahlen und Meldungen.
/// </remarks>
unit Atlas.Plugin.Build.Twin;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract.Matrix;

type
  TAtlasTwinTarget = record
    Platform: string;
    /// <summary>'' = Konfiguration der Bau-IDE.</summary>
    Config: string;
  end;

  TAtlasBuildTwin = class
  public
    /// <summary>Ziele aus dem Text (Trenner Komma, Semikolon oder Zeilenumbruch; „Plattform/Konfiguration“);
    /// leere und doppelte Einträge fallen weg.</summary>
    class function ParseTargets(const AText: string): TArray<TAtlasTwinTarget>; static;
    /// <summary>Ziel ATarget als Text „Plattform/Konfiguration“.</summary>
    class function TargetName(const ATarget: TAtlasTwinTarget): string; static;
    /// <summary>Argumente für pwsh: -File AScript -Project AProject [-Platform] [-Configuration] -Mode AMode
    /// -ContinueOnError -Json.</summary>
    class function Arguments(const AScript, AProject: string; const ATarget: TAtlasTwinTarget; const AMode: string):
      string; static;
    /// <summary>Zeilen aus dem JSON des Skripts für das Ziel ATarget. False mit Grund in AError, wenn es kein JSON mit
    /// „steps“ ist; ein Lauf, den das Skript selbst abbricht (kein "steps"), steht dann als Grund da.</summary>
    class function ParseResult(const AJson: string; const ATarget: TAtlasTwinTarget;
      out ARows: TArray<TAtlasMatrixRow>; out AError: string): Boolean; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.CommandLine,
  Atlas.Text.Json,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Matrix;

const
  cSeparator = '/';
  cArgsHead = '-NoProfile -ExecutionPolicy Bypass -File ';
  cArgProject = ' -Project ';
  cArgPlatform = ' -Platform ';
  cArgConfig = ' -Configuration ';
  cArgTail = ' -ContinueOnError -Json';
  cArgMode = ' -Mode ';
  cMsPerSecond = 1000;

function SeverityOf(const AText: string): TAtlasCompilerSeverity;
begin
  Result := TAtlasCompilerSeverity.Info;
  if AText.StartsWith('fatal', True) then
  begin
    Result := TAtlasCompilerSeverity.Fatal;
  end
  else if AText.StartsWith('error', True) then
  begin
    Result := TAtlasCompilerSeverity.Error;
  end
  else if AText.StartsWith('warn', True) then
  begin
    Result := TAtlasCompilerSeverity.Warning;
  end
  else if AText.StartsWith('hint', True) then
  begin
    Result := TAtlasCompilerSeverity.Hint;
  end;
end;

function MessageOf(AItem: TJSONObject): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.FileName := TJsonRead.Text(AItem, 'file');
  Result.Line := TJsonRead.Int(AItem, 'line');
  Result.Column := TJsonRead.Int(AItem, 'column');
  Result.Severity := SeverityOf(TJsonRead.Text(AItem, 'severity'));
  Result.Code := TJsonRead.Text(AItem, 'code');
  Result.Text := TJsonRead.Text(AItem, 'text');
end;

function RowOf(AStep: TJSONObject; const ATarget: TAtlasTwinTarget): TAtlasMatrixRow;
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mItem: TJSONObject;
  mReason: string;
  mCombo: TAtlasMatrixCombo;
begin
  mMessages := nil;
  for mItem in TJsonRead.Objects(AStep, 'messages') do
  begin
    mMessages := mMessages + [MessageOf(mItem)];
  end;
  mReason := TJsonRead.Text(AStep, 'reason');
  mCombo.Config := ChangeFileExt(ExtractFileName(TJsonRead.Text(AStep, 'project')), '');
  mCombo.Platform := ATarget.Platform;
  Result := TAtlasBuildMatrix.Built(mCombo, TJsonRead.Flag(AStep, 'ok'),
    Int64(TJsonRead.Int(AStep, 'seconds')) * cMsPerSecond, mMessages);
  if (mReason <> '') and (Result.State = TAtlasMatrixState.Failed) and (Length(mMessages) = 0) then
  begin
    Result.State := TAtlasMatrixState.NotBuilt;
    Result.Reason := mReason;
  end;
end;

{ TAtlasBuildTwin }

class function TAtlasBuildTwin.ParseTargets(const AText: string): TArray<TAtlasTwinTarget>;
var
  mPart: string;
  mTarget, mKnown: TAtlasTwinTarget;
  mAt: Integer;
  mDuplicate: Boolean;
begin
  Result := nil;
  for mPart in AText.Replace(#13#10, ',').Replace(#10, ',').Replace(';', ',').Split([',']) do
  begin
    mAt := mPart.IndexOf(cSeparator);
    mTarget := Default(TAtlasTwinTarget);
    if mAt < 0 then
    begin
      mTarget.Platform := mPart.Trim;
    end
    else
    begin
      mTarget.Platform := mPart.Substring(0, mAt).Trim;
      mTarget.Config := mPart.Substring(mAt + 1).Trim;
    end;
    mDuplicate := mTarget.Platform = '';
    for mKnown in Result do
    begin
      mDuplicate := mDuplicate or (SameText(mKnown.Platform, mTarget.Platform) and
        SameText(mKnown.Config, mTarget.Config));
    end;
    if not mDuplicate then
    begin
      Result := Result + [mTarget];
    end;
  end;
end;

class function TAtlasBuildTwin.TargetName(const ATarget: TAtlasTwinTarget): string;
begin
  Result := ATarget.Platform;
  if ATarget.Config <> '' then
  begin
    Result := Result + cSeparator + ATarget.Config;
  end;
end;

class function TAtlasBuildTwin.Arguments(const AScript, AProject: string; const ATarget: TAtlasTwinTarget;
  const AMode: string): string;
begin
  Result := cArgsHead + TTextCommandLine.Quote(AScript) + cArgProject +
    TTextCommandLine.Quote(AProject);
  if ATarget.Platform <> '' then
  begin
    Result := Result + cArgPlatform + TTextCommandLine.Quote(ATarget.Platform);
  end;
  if ATarget.Config <> '' then
  begin
    Result := Result + cArgConfig + TTextCommandLine.Quote(ATarget.Config);
  end;
  Result := Result + cArgMode + TTextCommandLine.Quote(AMode) + cArgTail;
end;

class function TAtlasBuildTwin.ParseResult(const AJson: string; const ATarget: TAtlasTwinTarget;
  out ARows: TArray<TAtlasMatrixRow>; out AError: string): Boolean;
var
  mRoot: TJSONObject;
  mStep: TJSONObject;
begin
  ARows := nil;
  AError := '';
  mRoot := TJsonRead.ParseObjectOrEmpty(AJson.Trim);
  try
    Result := TJsonRead.Items(mRoot, 'steps') <> nil;
    if not Result then
    begin
      AError := AJson.Trim;
      Exit;
    end;
    for mStep in TJsonRead.Objects(mRoot, 'steps') do
    begin
      ARows := ARows + [RowOf(mStep, ATarget)];
    end;
  finally
    mRoot.Free;
  end;
end;

end.
